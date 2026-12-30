import Foundation
import SwiftData
import Testing
@testable import Willist

/// 저장소 파일이 쓰기를 거부할 때 모델과 조회 결과가 저장된 값으로 돌아오는지 본다.
@MainActor
final class SaveFailureTests {
    private static let categoryDate = Date(timeIntervalSince1970: 1)
    private static let purchasedDate = Date(timeIntervalSince1970: 2)

    private let store: TestStore
    private let container: ModelContainer
    private let category: WishCategory
    private let pending: WishItem
    private let purchased: WishItem
    private var context: ModelContext { container.mainContext }

    init() throws {
        store = try TestStore()
        container = try store.open()
        category = WishCategory(name: "옷", createdAt: Self.categoryDate)
        pending = WishItem(category: category, url: URL(string: "https://a.com")!, title: "코트")
        purchased = WishItem(category: category, url: URL(string: "https://b.com")!, purchasedAt: Self.purchasedDate)
        context.insert(category)
        context.insert(pending)
        context.insert(purchased)
        try context.save()
        try store.rejectWrites()
    }

    @Test func 카테고리_추가() throws {
        try expectRestored { context.insert(WishCategory(name: "책")) }
    }

    @Test func 카테고리_이름_변경() throws {
        try expectRestored { category.name = "책" }
    }

    @Test func 카테고리_이름을_바꾸지_못하면_썸네일도_남는다() throws {
        try store.acceptWrites()
        category.thumbnail = CategoryThumbnail(emojis: "👕👖🧢", tint: .blue)
        try context.save()
        try store.rejectWrites()
        try expectRestored { _ = category.rename(to: "책") }
        #expect(category.emojis == "👕👖🧢" && category.tint == "Blue")
    }

    @Test func 카테고리_삭제() throws {
        try expectRestored { context.delete(category) }
    }

    @Test func 링크_추가() throws {
        try expectRestored { context.insert(WishItem(category: category, url: URL(string: "https://c.com")!)) }
    }

    @Test func 링크_수정() throws {
        var draft = LinkDraft(item: pending)
        draft.urlText = "https://c.com"
        draft.titleText = ""
        try expectRestored { _ = draft.apply(to: pending) }
    }

    @Test func 링크_삭제() throws {
        try expectRestored { context.delete(pending) }
    }

    @Test func 구입_체크() throws {
        try expectRestored { pending.togglePurchased() }
    }

    @Test func 구입_체크_해제() throws {
        try expectRestored { purchased.togglePurchased() }
    }

    @Test func 연달아_실패해도_되돌아온다() throws {
        try expectRestored { pending.togglePurchased() }
        try expectRestored { category.name = "책" }
        try expectRestored { context.delete(category) }
    }

    @Test func 다시_시도하면_그_변경만_저장된다() throws {
        try expectRestored { context.insert(WishCategory(name: "버려진 카테고리")) }
        try expectRestored { context.delete(pending) }
        try expectRestored { category.name = "책" }

        try store.acceptWrites()
        category.name = "책"
        try context.saveOrRollback()

        let saved = try store.open()
        let categories = try saved.mainContext.fetch(FetchDescriptor<WishCategory>())
        #expect(categories.map(\.name) == ["책"])
        #expect(categories.first?.items.count == 2)
    }

    private func expectRestored(after change: () -> Void, sourceLocation: SourceLocation = #_sourceLocation) throws {
        change()
        #expect(throws: (any Error).self, sourceLocation: sourceLocation) { try context.saveOrRollback() }

        #expect(!context.hasChanges, sourceLocation: sourceLocation)
        // 화면이 들고 있는 모델
        #expect(!category.isDeleted && category.modelContext != nil, sourceLocation: sourceLocation)
        #expect(category.name == "옷", sourceLocation: sourceLocation)
        #expect(category.items.pending.map(\.id) == [pending.id], sourceLocation: sourceLocation)
        #expect(category.items.purchased.map(\.id) == [purchased.id], sourceLocation: sourceLocation)
        #expect(pending.url.absoluteString == "https://a.com" && pending.title == "코트", sourceLocation: sourceLocation)
        #expect(purchased.purchasedAt == Self.purchasedDate, sourceLocation: sourceLocation)
        // 새로 조회한 목록
        #expect(try context.fetch(FetchDescriptor<WishCategory>()).map(\.name) == ["옷"], sourceLocation: sourceLocation)
        #expect(try context.fetchCount(FetchDescriptor<WishItem>()) == 2, sourceLocation: sourceLocation)
    }
}
