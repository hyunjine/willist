import Foundation

/// 링크 시트의 입력값. 저장하기 전까지 모델을 건드리지 않는다.
struct LinkDraft {
    var urlText: String {
        didSet {
            guard urlText != oldValue else { return }
            isURLEdited = true
            isTypingURL = !Self.isPasted(urlText, over: oldValue)
        }
    }
    var titleText: String

    /// 주소를 마지막으로 고친 것이 키보드 입력이면 true. 붙여넣었거나 자동으로 넣었으면 false.
    private(set) var isTypingURL = false

    private var isURLEdited = false
    private var autofilled: URL?

    init() {
        urlText = ""
        titleText = ""
    }

    init(item: WishItem) {
        urlText = item.url.absoluteString
        titleText = item.title ?? ""
    }

    /// 저장할 주소. 형식이 아니면 nil.
    var url: URL? { LinkURL.normalize(urlText) }

    /// 저장할 이름. 비어 있으면 nil.
    var title: String? {
        let text = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// 자동으로 넣은 주소. 고치거나 지웠으면 nil.
    var autofilledURL: URL? {
        autofilled?.absoluteString == urlText ? autofilled : nil
    }

    var guide: String {
        let base = "이름을 비워두면 목록에 링크 주소를 대신 보여줘요."
        return autofilledURL == nil ? base : "복사해 둔 링크를 자동으로 넣었어요. " + base
    }

    /// 클립보드 링크를 넣는다. 그 사이 URL 칸을 건드렸으면 넣지 않는다.
    mutating func autofill(_ link: URL) {
        guard !isURLEdited, urlText.isEmpty else { return }
        urlText = link.absoluteString
        autofilled = link
    }

    /// 카테고리에 넣을 새 링크. 주소가 형식이 아니면 nil.
    func makeItem(in category: WishCategory) -> WishItem? {
        url.map { WishItem(category: category, url: $0, title: title) }
    }

    /// 주소 · 이름만 반영한다. 주소가 실제로 바뀌었으면 true.
    func apply(to item: WishItem) -> Bool {
        guard let url else { return false }
        let isURLChanged = item.url != url
        if isURLChanged { item.url = url }
        if item.title != title { item.title = title }
        return isURLChanged
    }

    /// 한 번에 두 글자 이상 들어왔으면 붙여넣은 것으로 본다. URL 키보드의 ".com" 키는 입력이다.
    private static func isPasted(_ new: String, over old: String) -> Bool {
        let sameStart = zip(new, old).prefix { $0 == $1 }.count
        let tail = new.dropFirst(sameStart)
        let rest = old.dropFirst(sameStart)
        let sameEnd = zip(tail.reversed(), rest.reversed()).prefix { $0 == $1 }.count
        let inserted = tail.dropLast(sameEnd)
        return inserted.count > 1 && !inserted.hasPrefix(".")
    }
}
