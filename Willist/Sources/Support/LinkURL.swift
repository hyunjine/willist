import Foundation

/// 링크 주소 입력 규칙과 표시 형식. (구현: #3)
enum LinkURL {
    /// 입력값을 저장할 주소로 바꾼다. 형식이 아니면 nil.
    static func normalize(_ input: String) -> URL? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        return URL(string: text.contains("://") ? text : "https://" + text)
    }

    /// 이름이 없을 때 대신 보여줄 주소 (스킴 생략)
    static func displayAddress(_ url: URL) -> String { url.absoluteString }

    /// 도메인 (예: musinsa.com)
    static func domain(_ url: URL) -> String { url.host() ?? url.absoluteString }
}
