import Foundation
import Observation
import UIKit

/// 클립보드의 링크를 링크 추가 시트에 넣어 준다.
/// 클립보드 내용은 저장(`markSaved`) 전에는 어디에도 남기지 않는다.
@Observable
final class ClipboardLinkService {
    @ObservationIgnored private let clipboard: any ClipboardReading
    @ObservationIgnored private let defaults: UserDefaults
    /// 마지막으로 돌려준 링크와 그때의 changeCount
    @ObservationIgnored private var offered: (url: URL, changeCount: Int)?
    /// 이미 저장한 링크가 든 클립보드. 재부팅하면 changeCount 가 초기화되므로 메모리에만 둔다.
    @ObservationIgnored private var savedChangeCount: Int?

    private static let savedURLKey = "clipboard.lastSavedURL"

    convenience init() {
        self.init(clipboard: SystemClipboard(), defaults: .standard)
    }

    init(clipboard: any ClipboardReading, defaults: UserDefaults) {
        self.clipboard = clipboard
        self.defaults = defaults
    }

    /// 클립보드의 최근 항목이 자동으로 넣을 http(s) 링크이면 돌려준다.
    func linkForAutofill() async -> URL? {
        let changeCount = clipboard.changeCount
        guard changeCount != savedChangeCount, await clipboard.hasProbableLink() else { return nil }
        // 확인하는 사이 시트가 닫혔으면 붙여넣기 알림을 띄우지 않는다.
        guard !Task.isCancelled, let content = await clipboard.read() else { return nil }
        guard let url = ClipboardLinkParser.link(in: content) else { return nil }

        if ClipboardLinkParser.key(url) == defaults.string(forKey: Self.savedURLKey) {
            savedChangeCount = changeCount
            return nil
        }
        offered = (url, changeCount)
        return url
    }

    /// 자동으로 넣은 주소를 저장했을 때 부른다. 같은 주소를 다시 넣지 않는다.
    func markSaved(_ url: URL) {
        let key = ClipboardLinkParser.key(url)
        defaults.set(key, forKey: Self.savedURLKey)
        if let offered, ClipboardLinkParser.key(offered.url) == key {
            savedChangeCount = offered.changeCount
        }
    }
}

// MARK: - 클립보드 접근

struct ClipboardContent: Sendable {
    var url: URL?
    var string: String?
}

/// 테스트에서 바꿔 끼울 수 있는 클립보드
protocol ClipboardReading {
    var changeCount: Int { get }
    /// 링크가 있는지만 확인한다. 붙여넣기 알림이 뜨지 않는다.
    func hasProbableLink() async -> Bool
    /// 내용을 읽는다. 시스템이 붙여넣기 허용을 물을 수 있고, 거부하면 nil.
    func read() async -> ClipboardContent?
}

struct SystemClipboard: ClipboardReading {
    var pasteboard: UIPasteboard = .general

    var changeCount: Int { pasteboard.changeCount }

    func hasProbableLink() async -> Bool {
        if pasteboard.hasURLs { return true }
        let found = try? await pasteboard.detectedPatterns(for: [\.probableWebURL, \.links])
        return found?.isEmpty == false
    }

    func read() async -> ClipboardContent? {
        let pasteboard = pasteboard
        // 허용을 기다리는 동안 읽기가 멈추므로 메인 스레드 밖에서 읽는다.
        return await Task.detached {
            if pasteboard.hasURLs {
                // 거부했으면 다시 묻지 않도록 문자열은 읽지 않는다.
                guard let url = pasteboard.url else { return nil }
                return ClipboardContent(url: url, string: ClipboardLinkParser.isWebLink(url) ? nil : pasteboard.string)
            }
            return pasteboard.string.map { ClipboardContent(string: $0) }
        }.value
    }
}

// MARK: - 링크 찾기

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
