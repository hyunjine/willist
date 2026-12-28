import Testing
@testable import Willist

@MainActor
struct CategoryNameTests {
    @Test func 앞뒤_공백을_빼고_가운데_공백은_둔다() {
        #expect(CategoryName.normalize("  겨울 옷 \n") == "겨울 옷")
    }

    @Test func 비었거나_20자를_넘으면_거부한다() {
        #expect(CategoryName.normalize("") == nil)
        #expect(CategoryName.normalize(" \n ") == nil)
        #expect(CategoryName.normalize(String(repeating: "가", count: 21)) == nil)
    }

    @Test func 글자_수는_눈에_보이는_글자로_센다() {
        let family = String(repeating: "👨‍👩‍👧", count: 20)
        #expect(CategoryName.normalize(" \(family) ") == family)
        #expect(CategoryName.normalize("옷") == "옷")
    }
}
