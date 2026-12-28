import Testing
@testable import Willist

@MainActor
struct CategoryNameInputTests {
    private let filled = String(repeating: "가", count: 19)

    @Test func 스무_자까지는_그대로_둔다() {
        #expect(CategoryNameInput.limit(old: filled, new: filled + "ㅇ") == filled + "ㅇ")
        #expect(CategoryNameInput.limit(old: filled + "아", new: filled + "안") == filled + "안")
    }

    @Test func 꽉_찬_뒤_더_입력하면_이전_값을_지킨다() {
        #expect(CategoryNameInput.limit(old: filled + "안", new: filled + "안ㄴ") == filled + "안")
        #expect(CategoryNameInput.limit(old: filled + "안", new: filled + "아녀") == filled + "안")
    }

    @Test func 긴_글을_붙여넣으면_앞_스무_자만_남긴다() {
        let long = String(repeating: "나", count: 30)
        #expect(CategoryNameInput.limit(old: "", new: long) == String(repeating: "나", count: 20))
        #expect(CategoryNameInput.limit(old: filled + "안", new: long) == String(repeating: "나", count: 20))
    }
}
