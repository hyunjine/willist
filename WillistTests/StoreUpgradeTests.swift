import Foundation
import SwiftData
import Testing
@testable import Willist

/// 썸네일 필드가 없던 버전의 모델. 저장소에는 바깥 이름 없이 `WishCategory` 로 적힌다.
private enum Old {
    @Model
    final class WishCategory {
        @Attribute(.unique) var id: UUID
        var name: String
        var createdAt: Date
        @Relationship(deleteRule: .cascade, inverse: \WishItem.category)
        var items: [WishItem] = []

        init(id: UUID, name: String, createdAt: Date) {
            self.id = id
            self.name = name
            self.createdAt = createdAt
        }
    }

    @Model
    final class WishItem {
        @Attribute(.unique) var id: UUID
        var category: WishCategory?
        var url: URL
        var title: String?
        var createdAt: Date
        var purchasedAt: Date?
        @Attribute(.externalStorage) var thumbnail: Data?

        init(id: UUID, category: WishCategory, url: URL, title: String?, createdAt: Date, purchasedAt: Date?, thumbnail: Data?) {
            self.id = id
            self.category = category
            self.url = url
            self.title = title
            self.createdAt = createdAt
            self.purchasedAt = purchasedAt
            self.thumbnail = thumbnail
        }
    }

    @Model
    final class MigrationRecord {
        @Attribute(.unique) var name: String
        var completedAt: Date

        init(name: String, completedAt: Date) {
            self.name = name
            self.completedAt = completedAt
        }
    }
}

/// 필드를 더한 새 버전이 예전 저장소를 그대로 여는지 본다.
@MainActor
final class StoreUpgradeTests {
    private let root = FileManager.default.temporaryDirectory.appending(path: "upgrade-tests-\(UUID().uuidString)")
    private var group: URL { root.appending(path: "group") }
    private var store: URL { group.appending(path: "Library/Application Support/willist.store") }
    private let categoryID = UUID()
    private let itemID = UUID()
    private let url = URL(string: "https://example.com/%ED%95%9C?a=1#b")!
    private let large = Data((0..<600_000).map { UInt8(truncatingIfNeeded: $0 &* 31) })

    deinit { try? FileManager.default.removeItem(at: root) }

    private func makeOld(at url: URL, hasRecord: Bool) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let configuration = ModelConfiguration(url: url, cloudKitDatabase: .none)
        let container = hasRecord
            ? try ModelContainer(for: Old.WishCategory.self, Old.WishItem.self, Old.MigrationRecord.self, configurations: configuration)
            : try ModelContainer(for: Old.WishCategory.self, Old.WishItem.self, configurations: configuration)
        let context = ModelContext(container)
        let category = Old.WishCategory(id: categoryID, name: "옷", createdAt: Date(timeIntervalSince1970: 100.125))
        context.insert(category)
        context.insert(Old.WishItem(
            id: itemID, category: category, url: self.url, title: "코트", createdAt: Date(timeIntervalSince1970: 1),
            purchasedAt: Date(timeIntervalSince1970: 3.25), thumbnail: large
        ))
        if hasRecord { context.insert(Old.MigrationRecord(name: LegacyStoreMigration.recordName, completedAt: .now)) }
        try context.save()
    }

    private func expectKept(_ context: ModelContext) throws {
        let categories = try context.fetch(FetchDescriptor<WishCategory>())
        let category = try #require(categories.first)
        #expect(categories.count == 1)
        #expect(category.id == categoryID && category.name == "옷")
        #expect(category.createdAt == Date(timeIntervalSince1970: 100.125))
        #expect(category.emojis == nil && category.tint == nil)
        let item = try #require(category.items.first)
        #expect(category.items.count == 1)
        #expect(item.id == itemID && item.url == url && item.title == "코트")
        #expect(item.createdAt == Date(timeIntervalSince1970: 1) && item.purchasedAt == Date(timeIntervalSince1970: 3.25))
        #expect(item.thumbnail == large)
    }

    @Test func 예전_저장소를_열면_모두_그대로이고_썸네일만_비어_있다() throws {
        try makeOld(at: store, hasRecord: true)
        let context = ModelContext(try SharedStore.open(in: group))
        try expectKept(context)
        #expect(try context.fetchCount(FetchDescriptor<MigrationRecord>()) == 1)

        let category = try #require(try context.fetch(FetchDescriptor<WishCategory>()).first)
        category.thumbnail = CategoryThumbnail(emojis: "👕👖🧢", tint: .blue)
        try context.save()
        let reopened = try ModelContext(SharedStore.open(in: group)).fetch(FetchDescriptor<WishCategory>())
        #expect(reopened.first?.emojis == "👕👖🧢" && reopened.first?.tint == "Blue")
    }

    @Test func 앱_안에_있던_더_예전_저장소도_옮긴다() throws {
        let legacy = root.appending(path: "app/default.store")
        try makeOld(at: legacy, hasRecord: false)
        let container = try SharedStore.open(in: group)
        try LegacyStoreMigration.run(from: legacy, into: container)
        try expectKept(ModelContext(container))
    }

    /// 업데이트한 뒤 앱과 확장이 함께 처음 열 수 있다.
    @Test func 여러_곳에서_한꺼번에_처음_열어도_그대로다() async throws {
        try makeOld(at: store, hasRecord: true)
        let store = store
        let failures = await withTaskGroup(of: Bool.self) { tasks in
            for _ in 0..<6 {
                tasks.addTask { @concurrent in
                    let configuration = ModelConfiguration(url: store, cloudKitDatabase: .none)
                    return (try? ModelContainer(
                        for: WishCategory.self, WishItem.self, MigrationRecord.self, configurations: configuration
                    )) == nil
                }
            }
            var failures = 0
            for await failed in tasks where failed { failures += 1 }
            return failures
        }
        #expect(failures == 0)
        try expectKept(ModelContext(try SharedStore.open(in: group)))
    }
}
