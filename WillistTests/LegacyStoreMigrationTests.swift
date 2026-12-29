import Foundation
import SQLite3
import SwiftData
import Testing
@testable import Willist

@MainActor
final class LegacyStoreMigrationTests {
    /// 비교할 링크 한 건의 모든 값
    private struct Row: Equatable {
        var id: UUID
        var category: UUID?
        var url: URL
        var title: String?
        var createdAt: Date
        var purchasedAt: Date?
        var thumbnail: Data?
    }

    private let root = FileManager.default.temporaryDirectory.appending(path: "store-tests-\(UUID().uuidString)")
    private var legacy: URL { root.appending(path: "app/default.store") }
    private var group: URL { root.appending(path: "group") }
    /// 붙잡아 두면 저장한 내용이 -wal 에 남는다.
    private var openLegacy: ModelContainer?
    private let large = Data((0..<600_000).map { UInt8(truncatingIfNeeded: $0 &* 31) })

    deinit { try? FileManager.default.removeItem(at: root) }

    // MARK: 준비

    /// 이전 버전처럼 MigrationRecord 가 없는 저장소를 만든다.
    @discardableResult
    private func makeLegacy(keepOpen: Bool = false) throws -> (categories: [UUID], rows: [Row]) {
        try FileManager.default.createDirectory(at: legacy.deletingLastPathComponent(), withIntermediateDirectories: true)
        let container = try ModelContainer(
            for: WishCategory.self, WishItem.self,
            configurations: ModelConfiguration(url: legacy, cloudKitDatabase: .none)
        )
        if keepOpen { openLegacy = container }
        let context = ModelContext(container)
        let clothes = WishCategory(name: "옷", createdAt: Date(timeIntervalSince1970: 100.125))
        let empty = WishCategory(name: "빈 카테고리", createdAt: Date(timeIntervalSince1970: 200))
        context.insert(clothes)
        context.insert(empty)
        let url = URL(string: "https://example.com/%ED%95%9C?a=1#b")!
        context.insert(WishItem(category: clothes, url: url, title: "큰 썸네일", createdAt: Date(timeIntervalSince1970: 1), thumbnail: large))
        context.insert(WishItem(
            category: clothes, url: url, createdAt: Date(timeIntervalSince1970: 2.5),
            purchasedAt: Date(timeIntervalSince1970: 3.25), thumbnail: Data([1, 2, 3])
        ))
        context.insert(WishItem(url: url, title: "카테고리 없음", createdAt: Date(timeIntervalSince1970: 4)))
        try context.save()
        return ([clothes.id, empty.id], try rows(context))
    }

    private func rows(_ context: ModelContext) throws -> [Row] {
        try context.fetch(FetchDescriptor<WishItem>(sortBy: [SortDescriptor(\.createdAt)])).map {
            Row(id: $0.id, category: $0.category?.id, url: $0.url, title: $0.title,
                createdAt: $0.createdAt, purchasedAt: $0.purchasedAt, thumbnail: $0.thumbnail)
        }
    }

    /// 앱을 새로 켠 것처럼 저장소를 다시 열고 이전을 돌린다.
    private func launch() throws -> ModelContext {
        let container = try SharedStore.open(in: group)
        try LegacyStoreMigration.run(from: legacy, into: container)
        return ModelContext(container)
    }

    private func categories(_ context: ModelContext) throws -> [WishCategory] {
        try context.fetch(FetchDescriptor<WishCategory>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    private func files(in folder: URL) throws -> [String: Data] {
        let names = try FileManager.default.subpathsOfDirectory(atPath: folder.path)
        return names.reduce(into: [:]) { $0[$1] = try? Data(contentsOf: folder.appending(path: $1)) }
    }

    // MARK: 이전

    @Test func 모든_값과_관계를_옮긴다() throws {
        let old = try makeLegacy()
        let external = legacy.deletingLastPathComponent().appending(path: ".default_SUPPORT/_EXTERNAL_DATA")
        #expect(try FileManager.default.contentsOfDirectory(atPath: external.path).count == 1)

        let context = try launch()
        #expect(try rows(context) == old.rows)
        let categories = try categories(context)
        #expect(categories.map(\.id) == old.categories)
        #expect(categories.map(\.name) == ["옷", "빈 카테고리"])
        #expect(categories.map(\.createdAt) == [Date(timeIntervalSince1970: 100.125), Date(timeIntervalSince1970: 200)])
        #expect(categories.map(\.items.count) == [2, 0])
    }

    @Test func 아직_wal_에만_있는_데이터도_옮긴다() throws {
        let old = try makeLegacy(keepOpen: true)
        let wal = legacy.deletingLastPathComponent().appending(path: "default.store-wal")
        #expect(try Data(contentsOf: wal).count > 0)
        #expect(try rows(try launch()) == old.rows)
    }

    @Test func 원본_파일은_그대로_남는다() throws {
        try makeLegacy()
        let before = try files(in: legacy.deletingLastPathComponent())
        _ = try launch()
        #expect(try files(in: legacy.deletingLastPathComponent()) == before)
    }

    @Test func 다시_실행해도_늘어나지_않는다() throws {
        let old = try makeLegacy()
        _ = try launch()
        let context = try launch()
        #expect(try rows(context) == old.rows)
        #expect(try categories(context).count == 2)
        #expect(try context.fetchCount(FetchDescriptor<MigrationRecord>()) == 1)
    }

    @Test func 일부만_옮겨진_상태에서_이어진다() throws {
        let old = try makeLegacy()
        do {
            let context = ModelContext(try SharedStore.open(in: group))
            context.insert(WishCategory(id: old.categories[0], name: "옷", createdAt: Date(timeIntervalSince1970: 100.125)))
            let row = old.rows[0]
            context.insert(WishItem(id: row.id, url: row.url, title: row.title, createdAt: row.createdAt))
            try context.save()
        }
        let context = try launch()
        #expect(try rows(context) == old.rows)
        #expect(try categories(context).map(\.id) == old.categories)
    }

    @Test func 확장이_먼저_저장한_데이터와_합친다() throws {
        let old = try makeLegacy()
        do {
            let context = ModelContext(try SharedStore.open(in: group))
            let category = WishCategory(name: "공유", createdAt: Date(timeIntervalSince1970: 300))
            context.insert(category)
            context.insert(WishItem(
                category: category, url: URL(string: "https://example.com/shared")!, title: "공유한 링크",
                createdAt: Date(timeIntervalSince1970: 500)
            ))
            try context.save()
        }
        let context = try launch()
        let merged = try rows(context)
        #expect(Array(merged.prefix(3)) == old.rows)
        #expect(merged.map(\.title).last == "공유한 링크")
        #expect(try categories(context).map(\.name) == ["옷", "빈 카테고리", "공유"])
        #expect(try categories(context).last?.items.count == 1)
    }

    @Test func 옮긴_뒤_지운_항목은_되살아나지_않는다() throws {
        try makeLegacy()
        let first = try launch()
        try categories(first).forEach(first.delete)
        try first.fetch(FetchDescriptor<WishItem>()).forEach(first.delete)
        try first.save()

        let context = try launch()
        #expect(try rows(context).isEmpty)
        #expect(try categories(context).isEmpty)
    }

    @Test func 예전_저장소가_없으면_빈_저장소로_시작한다() throws {
        let context = try launch()
        #expect(try categories(context).isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<MigrationRecord>()) == 0)
    }

    @Test func 썸네일_파일이_사라졌어도_나머지는_옮긴다() throws {
        let old = try makeLegacy()
        try FileManager.default.removeItem(at: legacy.deletingLastPathComponent().appending(path: ".default_SUPPORT"))
        let context = try launch()
        #expect(try rows(context).map(\.id) == old.rows.map(\.id))
    }

    // MARK: 실패

    @Test func 읽지_못하면_실패하고_고친_뒤_다시_옮긴다() throws {
        let old = try makeLegacy()
        let folder = legacy.deletingLastPathComponent()
        let backup = root.appending(path: "backup")
        try FileManager.default.copyItem(at: folder, to: backup)
        let broken = Data(repeating: 0x5A, count: 8192)
        try broken.write(to: legacy)

        #expect(throws: (any Error).self) { try self.launch() }
        #expect(try Data(contentsOf: legacy) == broken)
        let group = ModelContext(try SharedStore.open(in: group))
        #expect(try group.fetchCount(FetchDescriptor<MigrationRecord>()) == 0)

        try FileManager.default.removeItem(at: folder)
        try FileManager.default.copyItem(at: backup, to: folder)
        #expect(try rows(try launch()) == old.rows)
    }

    @Test func 저장에_실패하면_아무것도_남기지_않고_다음에_다시_옮긴다() throws {
        let old = try makeLegacy()
        _ = try SharedStore.open(in: group)
        // 데이터를 다 넣은 뒤 완료 기록에서 실패하게 한다.
        try runSQL("CREATE TRIGGER reject BEFORE INSERT ON ZMIGRATIONRECORD BEGIN INSERT INTO missing_table VALUES (1); END")
        #expect(throws: (any Error).self) { try self.launch() }
        let failed = ModelContext(try SharedStore.open(in: group))
        #expect(try rows(failed).isEmpty)
        #expect(try categories(failed).isEmpty)

        try runSQL("DROP TRIGGER reject")
        #expect(try rows(try launch()) == old.rows)
    }

    private func runSQL(_ sql: String) throws {
        let url = group.appending(path: "Library/Application Support/willist.store")
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        try #require(sqlite3_open(url.path(percentEncoded: false), &database) == SQLITE_OK)
        try #require(sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK)
    }

    @Test func App_Group_이_없으면_다른_곳에_저장하지_않고_실패한다() {
        #expect(throws: SharedStore.Failure.appGroupUnavailable) { try SharedStore.open(in: nil) }
    }
}
