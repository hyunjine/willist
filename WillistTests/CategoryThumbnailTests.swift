import Foundation
import Testing
@testable import Willist

@MainActor
struct CategoryThumbnailTests {
    @Test(arguments: ["👕", "🏕️", "🧑‍🍳", "🏃‍♂️", "👩‍👧‍👦", "❤️", "☕", "🇰🇷", "👍🏽"])
    func 이모지_하나로_본다(_ text: String) {
        #expect(CategoryThumbnail.isEmoji(Character(text)))
    }

    @Test(arguments: ["b", "책", "1", "1️⃣", "©", "#", "❤", " ", "👩‍👦‍👦‍👦", "\u{1FAFF}", "\u{1F1E6}"])
    func 이모지로_보지_않는다(_ text: String) {
        #expect(!CategoryThumbnail.isEmoji(Character(text)))
    }

    @Test func 같은_그림은_한_번만_남긴다() {
        #expect(CategoryThumbnail.usable("🏃‍♂️🏃🏃‍♀️👟👟🏋️") == ["🏃‍♂️", "👟", "🏋️"])
        #expect(CategoryThumbnail.usable("☕☕️🕒🕖📱📲") == ["☕", "🕒", "📱"])
    }

    @Test func 서로_다른_세_개만_썸네일이_된다() {
        #expect(CategoryThumbnail(emojis: "📚🔖✏️📖", tint: .yellow)?.emojis == ["📚", "🔖", "✏️"])
        #expect(CategoryThumbnail(emojis: "book", tint: .yellow) == nil)
        #expect(CategoryThumbnail(emojis: "📚📚🔖", tint: .yellow) == nil)
    }

    @Test func 저장한_글자로_되돌린다() throws {
        let category = WishCategory(name: "캠핑")
        #expect(category.thumbnail == nil)
        category.thumbnail = CategoryThumbnail(emojis: "🏕️🧑‍🍳✏️", tint: .green)
        #expect(category.emojis == "🏕️🧑‍🍳✏️")
        #expect(category.tint == "Green")
        #expect(category.thumbnail?.emojis == ["🏕️", "🧑‍🍳", "✏️"])

        category.tint = "Neon"
        #expect(category.thumbnail == nil)
    }

    @Test func 이름을_바꾸면_썸네일을_비운다() {
        let category = WishCategory(name: "캠핑")
        category.thumbnail = CategoryThumbnail(emojis: "🏕️🔥🎒", tint: .green)
        #expect(!category.rename(to: "캠핑"))
        #expect(category.thumbnail != nil)
        #expect(category.rename(to: "책"))
        #expect(category.name == "책")
        #expect(category.emojis == nil && category.tint == nil)
    }
}
