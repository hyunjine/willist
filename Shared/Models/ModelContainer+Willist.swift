import Foundation
import SwiftData

extension ModelContainer {
    private static let schema = Schema([WishCategory.self, WishItem.self, MigrationRecord.self])

    /// 파일 저장소. 기기 안에만 저장한다. 앱과 확장은 `SharedStore` 로 연다.
    static func willist(at url: URL) throws -> ModelContainer {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        return try ModelContainer(for: schema, configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
    }

    /// 프리뷰 · 테스트용 메모리 저장소.
    static func willist(inMemory: Bool) -> ModelContainer {
        precondition(inMemory, "파일 저장소는 SharedStore 로 연다")
        do {
            let configuration = ModelConfiguration(isStoredInMemoryOnly: true, groupContainer: .none, cloudKitDatabase: .none)
            return try ModelContainer(for: schema, configurations: configuration)
        } catch {
            fatalError("메모리 저장소를 만들 수 없습니다: \(error)")
        }
    }
}
