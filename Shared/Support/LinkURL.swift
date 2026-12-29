import Foundation

/// 링크 주소 입력 규칙과 표시 형식.
enum LinkURL {
    /// 입력값을 저장할 주소로 바꾼다. 형식이 아니면 nil.
    static func normalize(_ input: String) -> URL? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.rangeOfCharacter(from: .newlines) == nil else { return nil }

        let scheme = httpScheme(of: text)
        let rest = scheme.map { text.dropFirst($0.count) } ?? text[...]
        let end = rest.firstIndex { "/?#".contains($0) } ?? rest.endIndex
        var authority = rest[..<end]

        var userInfo = ""
        if let at = authority.lastIndex(of: "@") {
            // 스킴 없이 @ 가 있으면 이메일이나 mailto: 로 본다.
            guard scheme != nil else { return nil }
            userInfo = encode(authority[..<at], allowed: userInfoAllowed) + "@"
            authority = authority[authority.index(after: at)...]
        }
        guard let host = validHostAndPort(authority) else { return nil }
        return URL(string: (scheme ?? "https://") + userInfo + host + encodeTail(rest[end...]))
    }

    /// 이름이 없을 때 대신 보여줄 주소 (스킴 생략)
    static func displayAddress(_ url: URL) -> String {
        var address = url.absoluteString
        if let scheme = httpScheme(of: address) { address.removeFirst(scheme.count) }
        if let host = url.host(), let range = address.range(of: host) {
            address.replaceSubrange(range, with: readableHost(url) ?? host)
        }
        if address.hasSuffix("/"), address.firstIndex(where: { "/?#".contains($0) }) == address.index(before: address.endIndex) {
            address.removeLast()
        }
        return decodeReadable(address)
    }

    /// 도메인 (예: musinsa.com)
    static func domain(_ url: URL) -> String {
        guard let host = readableHost(url) else { return url.absoluteString }
        let hasWWW = host.lowercased().hasPrefix("www.") && host.dropFirst(4).contains(".")
        return hasWWW ? String(host.dropFirst(4)) : host
    }
}

// MARK: - 입력 해석

private extension LinkURL {
    static let userInfoAllowed = CharacterSet.urlUserAllowed.union(CharacterSet(charactersIn: ":"))
    static let tailAllowed = CharacterSet.urlQueryAllowed
    static let labelAllowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))

    /// 맨 앞의 http:// · https:// 를 소문자로 돌려준다.
    static func httpScheme(of text: String) -> String? {
        ["https://", "http://"].first { text.lowercased().hasPrefix($0) }
    }

    /// 도메인 · IP · localhost 와 포트를 확인하고 소문자로 돌려준다.
    static func validHostAndPort(_ authority: Substring) -> String? {
        if authority.hasPrefix("[") {
            guard let close = authority.firstIndex(of: "]") else { return nil }
            let address = String(authority[authority.index(after: authority.startIndex)..<close])
            var buffer = in6_addr()
            let port = authority[authority.index(after: close)...]
            guard inet_pton(AF_INET6, address, &buffer) == 1, isValidPort(port) else { return nil }
            return "[\(address.lowercased())]\(port)"
        }
        let colon = authority.firstIndex(of: ":") ?? authority.endIndex
        let port = authority[colon...]
        guard let host = authority[..<colon].removingPercentEncoding?.lowercased(),
              isValidHost(host), isValidPort(port) else { return nil }
        return host + port
    }

    static func isValidHost(_ host: String) -> Bool {
        if host == "localhost" { return true }
        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2, let last = labels.last, labels.allSatisfy({ label in
            !label.isEmpty && !label.hasPrefix("-") && !label.hasSuffix("-")
                && label.unicodeScalars.allSatisfy(labelAllowed.contains)
        }) else { return false }
        // 숫자로 끝나면 도메인이 아니라 IPv4 여야 한다. (예: 3.14 는 거부)
        guard last.allSatisfy(\.isNumber) else { return true }
        return labels.count == 4 && labels.allSatisfy { $0.count <= 3 && UInt8($0) != nil }
    }

    /// 비어 있거나 ":1" ~ ":65535"
    static func isValidPort(_ port: Substring) -> Bool {
        if port.isEmpty { return true }
        let digits = port.dropFirst()
        guard port.hasPrefix(":"), digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return false }
        return (UInt16(digits) ?? 0) > 0
    }

    /// 경로 · 쿼리 · 프래그먼트. 첫 # 만 프래그먼트 구분자로 남긴다.
    static func encodeTail(_ tail: Substring) -> String {
        let parts = tail.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
        return parts.map { encode($0, allowed: tailAllowed) }.joined(separator: "#")
    }

    /// 이미 인코딩된 %XX 는 그대로 두고 나머지만 인코딩한다.
    /// (URL(string:) 에 맡기면 %XX 와 한글이 섞인 주소가 이중 인코딩된다)
    static func encode(_ text: Substring, allowed: CharacterSet) -> String {
        var result = ""
        var rest = text
        while let first = rest.first {
            if let escape = rest.prefixMatch(of: /%[0-9A-Fa-f]{2}/) {
                result += escape.output
                rest = rest[escape.range.upperBound...]
            } else {
                result += String(first).addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
                rest = rest.dropFirst()
            }
        }
        return result
    }
}

// MARK: - 표시

private extension LinkURL {
    /// 한글 도메인을 xn-- 대신 한글로 돌려준다.
    static func readableHost(_ url: URL) -> String? {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?.host ?? url.host()
    }

    /// 한글처럼 ASCII 가 아닌 글자만 푼다. %2F 같은 기호와 보이지 않는 글자는 그대로 둔다.
    static func decodeReadable(_ text: String) -> String {
        let hidden = CharacterSet.controlCharacters.union(.whitespacesAndNewlines)
        return text.replacing(/(?:%[89A-Fa-f][0-9A-Fa-f])+/) { match in
            guard let decoded = String(match.output).removingPercentEncoding,
                  decoded.rangeOfCharacter(from: hidden) == nil else { return String(match.output) }
            return decoded
        }
    }
}
