import CoreText
import UIKit

/// 카테고리 썸네일: 서로 다른 이모지 3개와 배경색.
nonisolated struct CategoryThumbnail: Equatable, Sendable {
    /// 배경색. 이름(rawValue)을 저장소에 저장하므로 바꾸지 않는다.
    enum Tint: String, CaseIterable, Sendable {
        case red = "Red", orange = "Orange", yellow = "Yellow", green = "Green"
        case mint = "Mint", blue = "Blue", purple = "Purple", brown = "Brown"
    }

    static let emojiCount = 3

    /// 대표 이모지가 맨 앞
    let emojis: [Character]
    let tint: Tint

    /// 쓸 수 있는 이모지가 3개보다 적으면 nil.
    init?(emojis: some Sequence<Character>, tint: Tint) {
        let usable = Self.usable(emojis)
        guard usable.count >= Self.emojiCount else { return nil }
        self.emojis = Array(usable.prefix(Self.emojiCount))
        self.tint = tint
    }

    /// 이모지만 남기고, 같은 그림은 처음 것만 남긴다.
    static func usable(_ characters: some Sequence<Character>) -> [Character] {
        var seen: Set<UInt32> = []
        return characters.filter { isEmoji($0) && seen.insert(kind(of: $0)).inserted }
    }

    /// 이 기기에서 그림 하나로 보이는 이모지인지. "1", "©" 처럼 글자로 보이는 것과
    /// 없는 조합이라 여러 그림으로 나뉘는 것(👩‍👦‍👦‍👦)은 아니다.
    static func isEmoji(_ character: Character) -> Bool {
        guard let value = character.unicodeScalars.first?.value,
              let first = character.unicodeScalars.first?.properties, first.isEmoji,
              first.isEmojiPresentation || character.unicodeScalars.contains("\u{FE0F}"),
              !character.unicodeScalars.contains("\u{20E3}"),
              // 국기가 되려면 글자가 두 개여야 한다.
              !(0x1F1E6...0x1F1FF).contains(value) || character.unicodeScalars.count == 2 else { return false }
        let text = NSAttributedString(string: String(character), attributes: [.font: UIFont.systemFont(ofSize: 20)])
        let runs = CTLineGetGlyphRuns(CTLineCreateWithAttributedString(text)) as? [CTRun] ?? []
        guard runs.count == 1, let run = runs.first, CTRunGetGlyphCount(run) == 1,
              let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] else { return false }
        return CTFontGetSymbolicTraits(font as! CTFont).contains(.traitColorGlyphs)
    }

    /// 성별과 피부색만 다른 사람(🏃 · 🏃‍♂️)과 바늘 위치만 다른 시계(🕒 · 🕖)는 같은 그림으로 본다.
    private static func kind(of emoji: Character) -> UInt32 {
        let value = emoji.unicodeScalars.first?.value ?? 0
        switch value {
        case 0x1F550...0x1F567: return 0x1F550
        case 0x1F4F2: return 0x1F4F1 // 📲 · 📱
        default: return value
        }
    }
}

extension WishCategory {
    /// 저장한 썸네일. 아직 만들지 않았거나 읽을 수 없으면 nil.
    var thumbnail: CategoryThumbnail? {
        get {
            guard let emojis, let tint = tint.flatMap(CategoryThumbnail.Tint.init) else { return nil }
            return CategoryThumbnail(emojis: emojis, tint: tint)
        }
        set {
            emojis = newValue.map { String($0.emojis) }
            tint = newValue?.tint.rawValue
        }
    }

    /// 이름을 바꾸고, 예전 이름으로 만든 썸네일을 비운다. 같은 이름이면 아무것도 바꾸지 않고 false.
    func rename(to name: String) -> Bool {
        guard name != self.name else { return false }
        self.name = name
        thumbnail = nil
        return true
    }
}
