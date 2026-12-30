import Foundation
import SwiftData
import Testing
@testable import Willist

@MainActor
struct ModelTests {
    let container = ModelContainer.willist(inMemory: true)
    var context: ModelContext { container.mainContext }

    private func item(_ name: String, in category: WishCategory, created: TimeInterval, purchased: TimeInterval? = nil) {
        context.insert(WishItem(
            category: category, url: URL(string: "https://example.com")!, title: name,
            createdAt: Date(timeIntervalSince1970: created),
            purchasedAt: purchased.map(Date.init(timeIntervalSince1970:))
        ))
    }

    @Test func 구입_예정은_최근_추가순_구입_완료는_최근_구입순() {
        let category = WishCategory(name: "옷")
        context.insert(category)
        item("a", in: category, created: 1)
        item("b", in: category, created: 2)
        item("c", in: category, created: 4, purchased: 10)
        item("d", in: category, created: 3, purchased: 20)
        #expect(category.items.pending.map(\.title) == ["b", "a"])
        #expect(category.items.purchased.map(\.title) == ["d", "c"])
    }

    @Test func 구입_체크를_풀면_구입한_날짜가_지워진다() {
        let item = WishItem(url: URL(string: "https://example.com")!)
        let now = Date(timeIntervalSince1970: 100)
        item.togglePurchased(now: now)
        #expect(item.purchasedAt == now)
        item.togglePurchased()
        #expect(item.purchasedAt == nil)
    }

    @Test func 카테고리를_지우면_링크도_지워진다() throws {
        let category = WishCategory(name: "옷")
        let other = WishCategory(name: "책")
        context.insert(category)
        context.insert(other)
        item("a", in: category, created: 1)
        item("b", in: other, created: 1)
        try context.save()
        context.delete(category)
        try context.save()
        #expect(try context.fetch(FetchDescriptor<WishItem>()).map(\.title) == ["b"])
    }
}
