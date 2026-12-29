import Foundation
import Testing
import UIKit
import UniformTypeIdentifiers
@testable import Willist

@MainActor
struct SharedContentTests {
    private let link = URL(string: "https://nike.com/kr/t/air-force-1-07")!

    private func item(_ providers: [NSItemProvider], content: String? = nil, title: String? = nil) -> NSExtensionItem {
        let item = NSExtensionItem()
        item.attachments = providers
        item.attributedContentText = content.map(NSAttributedString.init)
        item.attributedTitle = title.map(NSAttributedString.init)
        return item
    }

    private func text(_ string: String) -> NSItemProvider { NSItemProvider(object: string as NSString) }
    private func url(_ url: URL) -> NSItemProvider { NSItemProvider(object: url as NSURL) }

    @Test func 주소와_본문의_상품명을_찾는다() async {
        let content = await SharedContent.load(from: [item([url(link)], content: "에어포스 1 '07")])
        #expect(content.link == link)
        #expect(content.text == "에어포스 1 '07")
    }

    @Test func 글자에_섞인_링크를_찾는다() async {
        let content = await SharedContent.load(from: [item([text("에어포스 1 '07\n\(link.absoluteString)")])])
        #expect(content.link == link)
        #expect(content.text?.hasPrefix("에어포스 1 '07") == true)
    }

    @Test func 본문이나_제목에만_링크가_있어도_찾는다() async {
        #expect(await SharedContent.load(from: [item([], content: "신발 \(link.absoluteString)")]).link == link)
        #expect(await SharedContent.load(from: [item([], title: "신발 \(link.absoluteString)")]).link == link)
    }

    @Test func 여러_항목으로_나눠_준_이미지_주소_글자를_모두_본다() async {
        let image = NSItemProvider(object: UIImage(systemName: "link")!)
        let content = await SharedContent.load(from: [item([image]), item([text("에어포스")]), item([url(link)], title: "나이키")])
        #expect(content.link == link)
        #expect(content.text == "에어포스\n나이키")
    }

    @Test func 웹_주소가_아니면_글자에서_찾는다() async {
        let content = await SharedContent.load(from: [item([url(URL(string: "shop://item/1")!), text(link.absoluteString)])])
        #expect(content.link == link)
    }

    @Test func 형식을_public_text_로만_줘도_읽는다() async {
        let provider = NSItemProvider(item: "신발 \(link.absoluteString)" as NSString, typeIdentifier: UTType.text.identifier)
        #expect(await SharedContent.load(from: [item([provider])]).link == link)
    }

    @Test func 파일은_읽지_않는다() async throws {
        let file = URL.temporaryDirectory.appending(path: "\(UUID()).txt")
        try Data(link.absoluteString.utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let content = await SharedContent.load(from: [item([url(file)])])
        #expect(content.link == nil && content.text == nil)
    }

    @Test func 링크가_없으면_글자만_남는다() async {
        let content = await SharedContent.load(from: [item([text("링크 없는 글")])])
        #expect(content.link == nil)
        #expect(content.text == "링크 없는 글")
        #expect(await SharedContent.load(from: []).link == nil)
    }

    @Test func 같은_글자는_한_번만_남긴다() {
        #expect(SharedContent(urls: [], texts: ["신발", " 신발\n", "", "나이키"]).text == "신발\n나이키")
    }
}
