import Foundation
import SwiftData

/// 앱 컨테이너에 있던 예전 저장소를 App Group 저장소로 옮긴다.
///
/// - 옮긴 데이터와 완료 기록을 한 번에 저장한다. 중간에 끊기면 아무것도 남지 않아 다음 실행에 처음부터 다시 한다.
/// - 완료 기록이 있으면 다시 옮기지 않는다. 그래서 옮긴 뒤 지운 링크가 되살아나지 않는다.
/// - 원본은 고치거나 지우지 않는다. 복사본을 열어 읽는다.
enum LegacyStoreMigration {
    static let recordName = "legacy-default-store"

    /// SwiftData 가 App Group 없이 기본으로 쓰던 위치
    static var legacyURL: URL { .applicationSupportDirectory.appending(path: "default.store") }

    static func run(from legacy: URL = legacyURL, into container: ModelContainer) throws {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let name = recordName
        let records = FetchDescriptor<MigrationRecord>(predicate: #Predicate { $0.name == name })
        guard try context.fetchCount(records) == 0, try exists(legacy) else { return }

        let staging = FileManager.default.temporaryDirectory.appending(path: "legacy-migration")
        // 지난번에 중간에 끊겼으면 복사본이 남아 있다.
        if try exists(staging) { try FileManager.default.removeItem(at: staging) }
        defer { try? FileManager.default.removeItem(at: staging) }
        let source = ModelContext(try .willist(at: copy(legacy, to: staging)))
        source.autosaveEnabled = false

        try merge(source, into: context)
        context.insert(MigrationRecord(name: name))
        try context.save()
    }

    /// id 가 같은 것은 두 번 넣지 않는다. 확장이 먼저 저장한 데이터는 그대로 둔다.
    private static func merge(_ source: ModelContext, into target: ModelContext) throws {
        var categories = Dictionary(
            uniqueKeysWithValues: try target.fetch(FetchDescriptor<WishCategory>()).map { ($0.id, $0) }
        )
        for old in try source.fetch(FetchDescriptor<WishCategory>()) where categories[old.id] == nil {
            let category = WishCategory(id: old.id, name: old.name, createdAt: old.createdAt)
            target.insert(category)
            categories[old.id] = category
        }

        let items = Dictionary(uniqueKeysWithValues: try target.fetch(FetchDescriptor<WishItem>()).map { ($0.id, $0) })
        for old in try source.fetch(FetchDescriptor<WishItem>()) {
            let category = old.category.flatMap { categories[$0.id] }
            if let item = items[old.id] {
                // 일부만 옮겨진 링크는 빈 곳만 채운다.
                if item.category == nil { item.category = category }
                if item.thumbnail == nil { item.thumbnail = old.thumbnail }
            } else {
                target.insert(WishItem(
                    id: old.id, category: category, url: old.url, title: old.title,
                    createdAt: old.createdAt, purchasedAt: old.purchasedAt, thumbnail: old.thumbnail
                ))
            }
        }
    }

    /// 저장소 파일을 복사하고 복사본의 위치를 돌려준다.
    /// -shm 은 SQLite 가 -wal 로 다시 만드는 색인이라 복사하지 않는다.
    private static func copy(_ store: URL, to directory: URL) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let folder = store.deletingLastPathComponent()
        let file = store.lastPathComponent
        // 큰 썸네일은 .default_SUPPORT 폴더에 따로 들어 있다.
        let support = ".\(store.deletingPathExtension().lastPathComponent)_SUPPORT"
        for name in [file, file + "-wal", support] where try exists(folder.appending(path: name)) {
            try FileManager.default.copyItem(at: folder.appending(path: name), to: directory.appending(path: name))
        }
        return directory.appending(path: file)
    }

    /// 읽을 수 없는 것을 없는 것으로 여기지 않도록, "파일 없음" 이 아닌 오류는 던진다.
    private static func exists(_ url: URL) throws -> Bool {
        do {
            return try url.checkResourceIsReachable()
        } catch CocoaError.fileReadNoSuchFile {
            return false
        }
    }
}
