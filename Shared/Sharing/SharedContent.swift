import Foundation
import UniformTypeIdentifiers

/// 다른 앱이 공유한 내용에서 찾은 링크와 글자.
struct SharedContent {
    /// 저장할 http(s) 링크. 없으면 nil.
    let link: URL?
    /// 이름 추천에 쓸 글자. 앞의 것일수록 상품명일 가능성이 크다.
    let text: String?

    /// 주소로 준 링크를 먼저 쓰고, 없으면 글자에 섞인 링크를 찾는다.
    init(urls: [URL], texts: [String]) {
        var unique: [String] = []
        for text in texts {
            let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty, !unique.contains(text) { unique.append(text) }
        }
        let contents = urls.map { ClipboardContent(url: $0) } + unique.map { ClipboardContent(string: $0) }
        let link = contents.lazy.compactMap(ClipboardLinkParser.link(in:)).first
        self.link = link.map { LinkURL.normalize($0.absoluteString) ?? $0 }
        text = unique.isEmpty ? nil : unique.joined(separator: "\n")
    }

    /// 앱마다 담는 자리가 달라 첨부한 주소 · 글자와 본문 · 제목을 모두 살핀다. 이미지는 읽지 않는다.
    static func load(from items: [NSExtensionItem]) async -> SharedContent {
        var urls: [URL] = []
        var texts: [String] = []
        for provider in items.flatMap({ $0.attachments ?? [] }) where !provider.has(.fileURL) {
            if let url = await provider.sharedURL() { urls.append(url) }
            if let text = await provider.sharedText() { texts.append(text) }
        }
        texts += items.compactMap { $0.attributedTitle?.string }
        texts += items.compactMap { $0.attributedContentText?.string }
        return SharedContent(urls: urls, texts: texts)
    }
}

private extension NSItemProvider {
    func has(_ type: UTType) -> Bool {
        hasItemConformingToTypeIdentifier(type.identifier)
    }

    func sharedURL() async -> URL? {
        guard has(.url) else { return nil }
        return await withCheckedContinuation { continuation in
            _ = loadObject(ofClass: URL.self) { @Sendable url, _ in continuation.resume(returning: url) }
        }
    }

    func sharedText() async -> String? {
        // "public.text" 로만 주는 앱도 있다. HTML 처럼 글자 그대로가 아닌 형식은 받지 않는다.
        guard let type = has(.plainText) ? UTType.plainText.identifier
            : registeredTypeIdentifiers.first(where: { $0 == UTType.text.identifier }) else { return nil }
        return await withCheckedContinuation { continuation in
            loadItem(forTypeIdentifier: type) { @Sendable item, _ in
                let text = switch item {
                case let string as String: string
                case let attributed as NSAttributedString: attributed.string
                case let data as Data: String(data: data, encoding: .utf8)
                default: String?.none
                }
                continuation.resume(returning: text)
            }
        }
    }
}
