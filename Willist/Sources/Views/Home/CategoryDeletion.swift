/// 카테고리 삭제 확인 모달에 보여 줄 내용.
/// 지운 뒤 모달이 닫히는 동안 사라진 모델을 읽지 않도록 문구를 미리 만들어 둔다.
struct CategoryDeletion {
    let category: WishCategory
    let title: String
    let message: String

    init(_ category: WishCategory) {
        self.category = category
        title = "‘\(category.name)’ 카테고리를 삭제할까요?"
        // 구입 완료까지 포함한 전체 개수
        let count = category.items.count
        message = count == 0
            ? "되돌릴 수 없어요."
            : "안에 있는 링크 \(count)개도 함께 삭제되고, 되돌릴 수 없어요."
    }
}
