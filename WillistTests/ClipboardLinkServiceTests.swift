import Foundation
import Testing
import UIKit
@testable import Willist

@MainActor
struct ClipboardLinkServiceTests {
    private final class FakeClipboard: ClipboardReading {
        var changeCount = 1
        var probable = true
        var content: ClipboardContent?
        var readCount = 0

        func hasProbableLink() async -> Bool { probable }
        func read() async -> ClipboardContent? {
            readCount += 1
            return content
        }

        func copy(_ string: String) {
            content = ClipboardContent(string: string)
            changeCount += 1
        }
    }

    private let clipboard = FakeClipboard()
    private let defaults: UserDefaults

    init() throws {
        let suite = "ClipboardLinkServiceTests"
        defaults = try #require(UserDefaults(suiteName: "\(suite).\(UUID().uuidString)"))
    }

    private func service() -> ClipboardLinkService {
        ClipboardLinkService(clipboard: clipboard, defaults: defaults)
    }

    @Test func 링크가_없어_보이면_내용을_읽지_않는다() async {
        clipboard.copy("https://a.com")
        clipboard.probable = false
        #expect(await service().linkForAutofill() == nil)
        #expect(clipboard.readCount == 0)
    }

    @Test func 붙여넣기를_거부하면_nil() async {
        #expect(await service().linkForAutofill() == nil)
        #expect(clipboard.readCount == 1)
    }

    @Test func 저장하기_전에는_다시_넣고_아무것도_남기지_않는다() async {
        clipboard.copy("https://a.com/1")
        let service = service()
        let before = defaults.dictionaryRepresentation().count
        #expect(await service.linkForAutofill()?.absoluteString == "https://a.com/1")
        #expect(await service.linkForAutofill()?.absoluteString == "https://a.com/1")
        #expect(defaults.dictionaryRepresentation().count == before)
    }

    @Test func 저장한_주소는_내용을_읽지_않고_건너뛴다() async throws {
        clipboard.copy("https://a.com/1")
        let service = service()
        service.markSaved(try #require(await service.linkForAutofill()))
        #expect(await service.linkForAutofill() == nil)
        #expect(clipboard.readCount == 1)
    }

    @Test func 앱을_다시_켜도_저장한_주소는_넣지_않는다() async throws {
        clipboard.copy("https://A.com/")
        service().markSaved(try #require(URL(string: "https://a.com")))
        let relaunched = service()
        #expect(await relaunched.linkForAutofill() == nil)
        #expect(await relaunched.linkForAutofill() == nil)
        #expect(clipboard.readCount == 1)
    }

    @Test func 저장한_뒤_다른_링크를_복사하면_넣는다() async throws {
        clipboard.copy("https://a.com/1")
        let service = service()
        service.markSaved(try #require(await service.linkForAutofill()))
        clipboard.copy("https://a.com/2")
        #expect(await service.linkForAutofill()?.absoluteString == "https://a.com/2")
    }

    @Test(arguments: [
        (" https://a.com/1?x=%26 \n", "https://a.com/1?x=%26"),
        ("HTTP://a.com", "HTTP://a.com"),
        ("https://a.com/%ED%95%9C/한", "https://a.com/%ED%95%9C/%ED%95%9C"),
        ("이 신발 어때? https://a.com/1", "https://a.com/1"),
        ("[무신사] 코트\nhttps://a.com/1?a=1&b=2\n앱에서 보기", "https://a.com/1?a=1&b=2"),
        ("보기(https://a.com/x_(1)).", "https://a.com/x_(1)"),
        ("“https://a.com/1” 참고", "https://a.com/1"),
        ("https://a.com/1 그리고 https://a.com/1", "https://a.com/1"),
        ("https://a.com/?u=https://b.com 참고", "https://a.com/?u=https://b.com"),
    ])
    func 글에서_링크를_찾는다(text: String, expected: String) {
        #expect(ClipboardLinkParser.link(in: ClipboardContent(string: text))?.absoluteString == expected)
    }

    @Test(arguments: [
        "", "안녕하세요", "a.com/1", "ftp://a.com", "mailto:a@b.com", "https://",
        "https://a.com/1 https://b.com/2", "주소는 https://a.com/123입니다", "a.com?u=https://b.com 참고",
    ])
    func 분명한_링크가_아니면_nil(text: String) {
        #expect(ClipboardLinkParser.link(in: ClipboardContent(string: text)) == nil)
    }

    @Test func url_이_웹_링크가_아니면_문자열에서_찾는다() throws {
        let app = try #require(URL(string: "myapp://item/1"))
        let web = try #require(URL(string: "https://a.com/1"))
        #expect(ClipboardLinkParser.link(in: ClipboardContent(url: web, string: "코트")) == web)
        #expect(ClipboardLinkParser.link(in: ClipboardContent(url: app, string: "https://a.com/1")) == web)
        #expect(ClipboardLinkParser.link(in: ClipboardContent(url: app)) == nil)
    }

    @Test func 실제_클립보드에서_링크를_읽는다() async throws {
        let pasteboard = UIPasteboard.withUniqueName()
        defer { UIPasteboard.remove(withName: pasteboard.name) }
        let service = ClipboardLinkService(clipboard: SystemClipboard(pasteboard: pasteboard), defaults: defaults)

        pasteboard.url = URL(string: "https://a.com/1")
        #expect(await service.linkForAutofill()?.absoluteString == "https://a.com/1")
        pasteboard.string = "https://a.com/2"
        #expect(await service.linkForAutofill()?.absoluteString == "https://a.com/2")
        pasteboard.string = "이 코트 어때? https://a.com/3 예쁘다"
        #expect(await service.linkForAutofill()?.absoluteString == "https://a.com/3")
        pasteboard.string = "안녕하세요"
        #expect(await SystemClipboard(pasteboard: pasteboard).hasProbableLink() == false)
    }
}
