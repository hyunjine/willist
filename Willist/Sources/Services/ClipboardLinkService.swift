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
