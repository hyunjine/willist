import SwiftData

extension ModelContext {
    /// 바로 저장한다. 실패하면 저장하지 못한 변경을 모두 되돌리고 오류를 던진다.
    func saveOrRollback() throws {
        do {
            try save()
        } catch {
            rollback()
            reloadModels()
            throw error
        }
    }

    /// rollback 만으로는 화면이 들고 있는 모델의 값이 돌아오지 않아 저장소에서 다시 읽는다.
    private func reloadModels() {
        // 저장 실패 후 첫 조회에는 되돌린 변경이 그대로 섞여 나오므로 한 번 버린다.
        _ = try? fetchCount(FetchDescriptor<WishCategory>())
        _ = try? fetch(FetchDescriptor<WishItem>())
        _ = try? fetch(FetchDescriptor<WishCategory>())
    }
}
