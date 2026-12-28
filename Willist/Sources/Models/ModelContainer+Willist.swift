import SwiftData

extension ModelContainer {
    /// 앱 저장소. 기기 안에만 저장한다.
    static func willist(inMemory: Bool = false) -> ModelContainer {
        do {
            return try ModelContainer(
                for: WishCategory.self, WishItem.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
            )
        } catch {
            fatalError("저장소를 열 수 없습니다: \(error)")
        }
    }
}
