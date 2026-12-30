import Foundation

/// 클립보드나 다른 앱의 공유에서 받은 내용
struct ClipboardContent: Sendable {
    var url: URL?
    var string: String?
}

/// 받은 내용에서 저장할 http(s) 링크를 찾는다. "상품명 + 링크" 처럼 글자에 섞인 링크도 찾는다.
enum ClipboardLinkParser {
    static func link(in content: ClipboardContent) -> URL? {
        if let url = content.url, isWebLink(url) { return url }
        return content.string.flatMap(link(in:))
    }

    /// 비교용 주소. 스킴 · 호스트의 대소문자와 경로 없는 끝 / 는 무시한다.
    static func key(_ url: URL) -> String {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: true) else { return url.absoluteString }
        parts.scheme = parts.scheme?.lowercased()
        parts.encodedHost = parts.encodedHost?.lowercased()
        if parts.percentEncodedPath == "/" { parts.percentEncodedPath = "" }
        return parts.string ?? url.absoluteString
    }

    private static func link(in string: String) -> URL? {
        let text = string.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
           text.prefixMatch(of: /https?:\/\//.ignoresCase()) != nil {
            return webLink(text)
        }
        return linkInSentence(text)
    }

    /// 문장 속 링크. 서로 다른 링크가 여럿이거나 끝이 분명하지 않으면 nil.
    private static func linkInSentence(_ text: String) -> URL? {
        // 다른 주소의 쿼리에 든 링크(a.com?u=https://…)는 뽑지 않는다.
        let pattern = #"(?<![A-Za-z0-9=&?/%_.-])https?://[^\s<>"“”‘’「」『』【】《》]+"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return nil }
        let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
        let links = Set(matches.compactMap { Range($0.range, in: text) }.map { trimEnd(text[$0]) })
        // 한글이 붙어 있으면(…/123입니다) 어디까지가 주소인지 알 수 없다.
        guard links.count == 1, let link = links.first, link.allSatisfy(\.isASCII) else { return nil }
        return webLink(link)
    }

    /// 문장 부호와 짝이 없는 닫는 괄호를 뗀다.
    private static func trimEnd(_ link: Substring) -> String {
        var link = link
        while let last = link.last {
            let isUnpairedClose = [(")", "("), ("]", "["), ("}", "{")].contains { close, open in
                String(last) == close && link.count { String($0) == close } > link.count { String($0) == open }
            }
            guard ".,!?;:'…。，！？~*".contains(last) || isUnpairedClose else { break }
            link.removeLast()
        }
        return String(link)
    }

    private static func webLink(_ text: String) -> URL? {
        // 그대로 유효하면 그대로 쓴다. 아니면 경로의 %XX 는 두고 나머지만 인코딩한다.
        let url = URL(string: text, encodingInvalidCharacters: false)
            ?? URL(string: encodeTail(text), encodingInvalidCharacters: false)
            ?? URL(string: text)
        return url.flatMap { isWebLink($0) ? $0 : nil }
    }

    private static func encodeTail(_ text: String) -> String {
        guard let match = text.prefixMatch(of: /[^:]+:\/\/[^\/?#]*/) else { return text }
        let allowed = CharacterSet.urlQueryAllowed.union(CharacterSet(charactersIn: "%#"))
        let tail = text[match.range.upperBound...].addingPercentEncoding(withAllowedCharacters: allowed)
        return match.output + (tail ?? "")
    }

    nonisolated static func isWebLink(_ url: URL) -> Bool {
        ["http", "https"].contains(url.scheme?.lowercased()) && url.host()?.isEmpty == false
    }
}
