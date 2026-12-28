import Foundation
import SwiftData
import Testing
@testable import Willist

@MainActor
struct CategoryDeletionTests {
    private let container = ModelContainer.willist(inMemory: true)

    @Test func 구입_완료를_포함한_링크_수를_알린다() {
        let category = WishCategory(name: "옷")
        container.mainContext.insert(category)
        for purchasedAt in [nil, nil, Date.now] {
            container.mainContext.insert(WishItem(
                category: category, url: URL(string: "https://example.com")!, purchasedAt: purchasedAt
            ))
        }
        let deletion = CategoryDeletion(category)
        #expect(deletion.title == "‘옷’ 카테고리를 삭제할까요?")
        #expect(deletion.message == "안에 있는 링크 3개도 함께 삭제되고, 되돌릴 수 없어요.")
    }

    @Test func 링크가_없으면_되돌릴_수_없다고만_알린다() {
        let category = WishCategory(name: "캠핑")
        container.mainContext.insert(category)
        #expect(CategoryDeletion(category).message == "되돌릴 수 없어요.")
    }
}
