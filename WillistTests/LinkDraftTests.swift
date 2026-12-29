import Foundation
import SwiftData
import Testing
@testable import Willist

@MainActor
struct LinkDraftTests {
    let container = ModelContainer.willist(inMemory: true)
    let link = URL(string: "https://musinsa.com/products/3857421")!

    @Test func 클립보드_링크를_넣으면_안내가_바뀐다() {
        var draft = LinkDraft()
        let base = draft.guide
        draft.autofill(link)
        #expect(draft.urlText == link.absoluteString)
        #expect(draft.url == link)
        #expect(draft.autofilledURL == link)
        #expect(draft.guide == "복사해 둔 링크를 자동으로 넣었어요. " + base)
    }

    @Test(arguments: ["", "https://musinsa.com/products/1"])
    func 자동으로_넣은_주소를_고치거나_지우면_자동_입력이_아니다(text: String) {
        var draft = LinkDraft()
        draft.autofill(link)
        draft.urlText = text
        #expect(draft.autofilledURL == nil)
        #expect(draft.guide == LinkDraft().guide)
    }

    @Test func 이름만_입력해도_자동_입력은_유지된다() {
        var draft = LinkDraft()
        draft.titleText = "코트"
        draft.autofill(link)
        #expect(draft.autofilledURL == link)
        #expect(draft.titleText == "코트")
    }

    @Test func 먼저_입력한_URL은_덮어쓰지_않는다() {
        var draft = LinkDraft()
        draft.urlText = "nike.com"
        draft.autofill(link)
        #expect(draft.urlText == "nike.com")
        #expect(draft.autofilledURL == nil)
    }

    @Test func 입력했다_지운_뒤에도_넣지_않는다() {
        var draft = LinkDraft()
        draft.urlText = "n"
        draft.urlText = ""
        draft.autofill(link)
        #expect(draft.urlText.isEmpty)
    }

    @Test func 이름은_앞뒤_공백을_빼고_비면_없다() {
        var draft = LinkDraft()
        draft.titleText = "  울 코트 \n"
        #expect(draft.title == "울 코트")
        draft.titleText = "   "
        #expect(draft.title == nil)
    }

    @Test func URL이_비면_링크를_만들지_않는다() {
        let category = WishCategory(name: "옷")
        container.mainContext.insert(category)
        #expect(LinkDraft().makeItem(in: category) == nil)
        #expect(category.items.isEmpty)
    }

    @Test func 새_링크는_카테고리에_들어간다() throws {
        let category = WishCategory(name: "옷")
        container.mainContext.insert(category)
        var draft = LinkDraft()
        draft.autofill(link)
        let item = try #require(draft.makeItem(in: category))
        container.mainContext.insert(item)
        try container.mainContext.save()
        #expect(category.items.map(\.url) == [link])
        #expect(item.title == nil)
    }

    @Test func 수정은_저장할_때만_반영하고_날짜는_그대로다() {
        let created = Date(timeIntervalSince1970: 1)
        let purchased = Date(timeIntervalSince1970: 2)
        let item = WishItem(url: link, title: "코트", createdAt: created, purchasedAt: purchased)
        var draft = LinkDraft(item: item)
        draft.titleText = ""
        #expect(item.title == "코트")
        #expect(draft.apply(to: item) == false)
        #expect(item.title == nil)

        draft.urlText = "https://nike.com/kr"
        #expect(item.url == link)
        #expect(draft.apply(to: item) == true)
        #expect(item.url.absoluteString == "https://nike.com/kr")
        #expect(item.createdAt == created)
        #expect(item.purchasedAt == purchased)
    }

    @Test func 자동으로_넣거나_붙여넣은_주소는_입력_중이_아니다() {
        var draft = LinkDraft()
        draft.autofill(link)
        #expect(!draft.isTypingURL)
        draft.urlText += "/"
        #expect(draft.isTypingURL)
        draft.urlText = "https://nike.com/kr/t/1"
        #expect(!draft.isTypingURL)
        draft.urlText = ""
        draft.urlText = "nike.com/kr"
        #expect(!draft.isTypingURL)
    }

    @Test(arguments: [
        ("nike", "nike."), ("nike", "nike.com"), ("nike.com/kr", "nike.com/k"),
        ("nke.com", "nike.com"), ("nike.com/ㅎ", "nike.com/하"), ("nike.com/kr", "nike.com"),
    ])
    func 키보드로_고친_주소는_입력_중이다(old: String, new: String) {
        var draft = LinkDraft()
        draft.urlText = old
        draft.urlText = new
        #expect(draft.isTypingURL)
    }
}
