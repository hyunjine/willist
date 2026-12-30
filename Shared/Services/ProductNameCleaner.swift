import Foundation

/// 페이지 제목이나 공유된 글자에서 상품명만 남긴다. 확실한 군더더기만 지우고, 애매하면 그대로 둔다.
nonisolated enum ProductNameCleaner {
    /// 추천 이름의 최대 글자 수. 넘으면 단어 경계에서 자른다.
    static let maxLength = 80

    /// 페이지 제목에서 만든 이름. 오류 페이지이거나 쇼핑몰 이름 · 홍보 문구뿐이면 nil.
    static func name(fromTitle title: String, url: URL) -> String? {
        let shop = ShopContext(url: url)
        var text = normalize(title)
        guard !isErrorPage(text), !shop.isShopName(text) else { return nil }

        text = removeStoreFormat(text, shop: shop)
        text = removePromotionBrackets(text)
        text = removeLeadingShop(text, shop: shop)
        text = removeTrailingJunk(text, shop: shop)
        text = text.replacing(/\s+(?:구입하기|구매하기|쇼핑하기)$/, with: "")
        text = truncate(unquote(tidy(text)))

        guard isName(text), !isJunk(text, shop: shop) else { return nil }
        return text
    }

    /// "나이키 에어포스 1 https://…" 처럼 링크와 함께 공유된 글자에 든 상품명. 없으면 nil.
    static func name(fromSharedText text: String, url: URL) -> String? {
        let withoutLinks = text
            .replacing(/https?:\/\/\S+/.ignoresCase(), with: "\n")
            .replacing(/(?:www\.\S+|(?:[a-z0-9\-]+\.)+[a-z]{2,}\/\S*)/.ignoresCase(), with: "\n")
        for line in withoutLinks.split(whereSeparator: \.isNewline) {
            let line = normalize(String(line))
            // 상품명이 아니라 본문을 공유한 경우
            guard line.count <= 150, !isSharePhrase(line) else { continue }
            if let name = name(fromTitle: line, url: url) { return name }
        }
        return nil
    }

    /// 쇼핑몰 이름이나 홍보 문구뿐인지
    static func isJunk(_ text: String, url: URL) -> Bool {
        isJunk(text, shop: ShopContext(url: url))
    }
}

// MARK: - 정리 단계

private nonisolated extension ProductNameCleaner {
    static func normalize(_ text: String) -> String {
        var text = text.precomposedStringWithCanonicalMapping
        for (entity, character) in [
            ("&nbsp;", " "), ("&quot;", "\""), ("&#39;", "'"), ("&#x27;", "'"), ("&apos;", "'"),
            ("&lt;", "<"), ("&gt;", ">"), ("&amp;", "&"),
        ] {
            text = text.replacingOccurrences(of: entity, with: character, options: .caseInsensitive)
        }
        // 폭 없는 공백과 제어 문자. 줄바꿈은 아래에서 공백이 된다.
        text = text.replacing(/[\u{200B}\u{200E}\u{200F}\u{2060}\u{FEFF}\u{202A}-\u{202E}]/, with: "")
        return text.split { $0.isWhitespace || $0.unicodeScalars.allSatisfy(CharacterSet.controlCharacters.contains) }
            .joined(separator: " ")
    }

    /// 쇼핑몰마다 정해진 제목 형식
    static func removeStoreFormat(_ text: String, shop: ShopContext) -> String {
        switch shop.format {
        case .naver:
            // 상품명 : 스토어 이름
            return cut(text, atLast: " : ")
        case .amazon:
            // Amazon.com: 상품명 : 분류
            return cut(text, atLast: " : ")
        case .books:
            // 책 제목 | 지은이 | 출판사 - 서점
            return text.firstRange(of: /\s*\|\s*/).map { String(text[..<$0.lowerBound]) } ?? text
        case .musinsa:
            // 브랜드(BRAND) 상품명
            guard let match = text.prefixMatch(of: /([가-힣][가-힣0-9 ]*)\([A-Z0-9][A-Z0-9 &.'\-]+\)\s+/) else { return text }
            return match.output.1 + " " + text[match.range.upperBound...]
        case .general:
            return text
        }
    }

    static func cut(_ text: String, atLast separator: String) -> String {
        guard let range = text.range(of: separator, options: .backwards), range.lowerBound > text.startIndex else { return text }
        return String(text[..<range.lowerBound])
    }

    /// [무료배송] · (기획/단품) 처럼 판매 조건만 든 괄호를 지운다. 색상 · 용량 괄호는 둔다.
    static func removePromotionBrackets(_ text: String) -> String {
        text.replacing(/[\[(【]([^\[\]()【】]*)[\])】]/) { match in
            isPromotion(match.output.1) ? " " : String(match.output.0)
        }
    }

    static func isPromotion(_ content: Substring) -> Bool {
        let text = content.trimmingCharacters(in: .whitespaces)
        if text.contains(/무료\s?배송|당일\s?(?:발송|출고|배송)|오늘\s?출발|특가|할인|쿠폰|사은품|증정|재입고|\d+\s?%/) { return true }
        let words = text.lowercased().split { "/,· ".contains($0) }.map(String.init)
        return !words.isEmpty && words.allSatisfy {
            promotionWords.contains($0) || ShopContext.marketplaces.contains($0)
        }
    }

    static func removeLeadingShop(_ text: String, shop: ShopContext) -> String {
        guard let separator = text.firstRange(of: /\s*\|\s*|\s+[\-–—:]\s+|:\s+/),
              shop.isMarketplace(String(text[..<separator.lowerBound])) else { return text }
        return String(text[separator.upperBound...])
    }

    /// 마지막 구분자 뒤가 쇼핑몰 이름이나 군더더기인 동안 뗀다.
    static func removeTrailingJunk(_ text: String, shop: ShopContext) -> String {
        var text = tidy(text)
        while let separator = text.ranges(of: /\s*[|｜]\s*|\s+[\-–—:·•]\s+|[.,]\s+/).last,
              isJunk(String(text[separator.upperBound...]), shop: shop) {
            text = tidy(String(text[..<separator.lowerBound]))
        }
        return text
    }

    static func tidy(_ text: String) -> String {
        text.split(separator: " ").joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: " |｜:-–—,·•/"))
    }

    /// 전체를 감싼 따옴표만 뗀다. ('07 같은 표기는 둔다)
    static func unquote(_ text: String) -> String {
        for (open, close) in [("\"", "\""), ("“", "”"), ("'", "'"), ("‘", "’")] {
            guard text.count > 2, text.hasPrefix(open), text.hasSuffix(close) else { continue }
            let inner = String(text.dropFirst().dropLast())
            if !inner.contains(open), !inner.contains(close) { return tidy(inner) }
        }
        return text
    }

    static func truncate(_ text: String) -> String {
        guard text.count > maxLength else { return text }
        let head = text.prefix(maxLength)
        let end = text[head.endIndex] == " " ? head.endIndex : head.lastIndex(of: " ") ?? head.endIndex
        return tidy(String(head[..<end]))
    }
}

// MARK: - 판별

private nonisolated extension ProductNameCleaner {
    static let promotionWords: Set<String> = [
        "단독", "정품", "공식", "기획", "기획세트", "단품", "한정", "무배", "신상", "품절", "예약", "예약판매",
        "new", "best", "hot", "sale", "1+1", "2+1", "택1", "ad", "광고", "쇼핑",
    ]

    static func isJunk(_ text: String, shop: ShopContext) -> Bool {
        shop.isShopName(text) || isBoilerplate(text) || isSlogan(text)
    }

    /// 상품 이름이 될 수 없는 짧은 문구
    static func isBoilerplate(_ text: String) -> Bool {
        text.wholeMatch(of: /(?:(?:사이즈|상품|구매|리얼)?\s?[&\/,·]?\s?(?:후기|리뷰)|가격\s?비교|최저가|(?:상품|제품)\s?(?:상세|정보|상세\s?정보|상세\s?페이지)?|추천|홈|메인|로그인|home|login|log in|sign in|untitled|loading\.*|error|404|403)[.!]?/.ignoresCase()) != nil
    }

    static func isSlogan(_ text: String) -> Bool {
        text.contains(/합리적인 가격|(?:제품|상품|온라인) 쇼핑$|매장\. |(?:만나|확인해\s?|둘러|경험해\s?)보세요|쇼핑하세요|즐기세요|쇼핑의 (?:모든 것|시작)/)
    }

    /// 상품 이름에도 나올 만한 낱말 하나로는 판단하지 않는다.
    static func isErrorPage(_ text: String) -> Bool {
        text.contains(/access denied|attention required|just a moment|cloudflare|are you (?:a )?(?:human|robot)|robot check|captcha|(?:page|file) not found|^(?:4\d\d|5\d\d)\b.*(?:not found|forbidden|error|unavailable|denied|gateway)|^(?:forbidden|not found|bad gateway|service unavailable|internal server error)|잠시만 기다려|찾을 수 없|접근이? ?(?:거부|제한|차단)|(?:서비스|시스템) 점검|존재하지 않는|오류가 발생|에러가 발생|보안\s?문자|자동 입력 방지|^(?:오류|에러)(?: 페이지| 안내)?$/.ignoresCase())
    }

    static func isSharePhrase(_ line: String) -> Bool {
        line.contains(/추천합니다|추천해요|추천드|공유(?:합니다|했|하기|받)|어때요|어떠세요|이 상품|앱에서 (?:보기|열기)|다운로드|구경하|보러\s?가기/)
    }

    static func isName(_ text: String) -> Bool {
        // 공유된 글자의 가격 줄
        if text.wholeMatch(of: /(?:₩|\$|KRW)?\s?[\d,.]+\s?(?:원|won|krw)?/.ignoresCase()) != nil,
           text.contains(/[,.₩$원]/) { return false }
        return text.count { $0.isLetter || $0.isNumber } >= 2
    }
}

// MARK: - 쇼핑몰

/// 링크 주소로 알아낸 쇼핑몰. 브랜드 이름은 그 브랜드의 사이트에서만 쇼핑몰 이름으로 본다.
private nonisolated struct ShopContext {
    enum Format { case general, naver, amazon, books, musinsa }

    let format: Format
    private let siteNames: Set<String>

    init(url: URL) {
        let host = url.host()?.lowercased() ?? ""
        let labels = host.split(separator: ".").map(String.init)

        let isNaver = ["smartstore.naver.com", "brand.naver.com", "shopping.naver.com", "naver.me"]
            .contains { host == $0 || host.hasSuffix("." + $0) }
        format = if isNaver { .naver }
            else if labels.contains("amazon") { .amazon }
            else if !Set(labels).isDisjoint(with: ["yes24", "aladin", "kyobobook"]) { .books }
            else if labels.contains(where: { $0.hasPrefix("musinsa") }) { .musinsa }
            else { .general }

        var names = Set(labels.dropLast().filter { $0.count >= 3 })
        for (key, koreanName) in Self.brands where labels.contains(where: { $0.contains(key) }) {
            names.formUnion([key, koreanName])
        }
        siteNames = names
    }

    /// 쇼핑몰 이름과 꾸미는 말뿐인지. (예: "UNIQLO KR", "감도 깊은 취향 셀렉트샵 29CM")
    func isShopName(_ text: String) -> Bool {
        isShopName(text, names: Self.marketplaces.union(siteNames), acceptsStoreWords: true)
    }

    /// 어느 사이트에서든 쇼핑몰로 볼 이름인지
    func isMarketplace(_ text: String) -> Bool {
        isShopName(text, names: Self.marketplaces, acceptsStoreWords: false)
    }

    private func isShopName(_ text: String, names: Set<String>, acceptsStoreWords: Bool) -> Bool {
        let words = text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        guard !words.isEmpty else { return false }
        if names.contains(words.joined()) { return true }

        let others = words.filter { !names.contains($0) }
        let rest = others.filter { !Self.modifiers.contains($0) && !Self.storeWords.contains($0) }
        let hasShop = others.count < words.count || names.contains(rest.joined())
        if hasShop {
            // "AliExpress 15" 처럼 붙는 번호
            return names.contains(rest.joined()) || rest.allSatisfy { $0.allSatisfy(\.isNumber) }
        }
        return acceptsStoreWords && rest.isEmpty && others.contains(where: Self.storeWords.contains)
    }

    static let marketplaces: Set<String> = [
        "무신사", "musinsa", "29cm", "쿠팡", "coupang", "네이버", "naver", "스마트스토어", "네이버쇼핑", "네이버플러스",
        "브랜드스토어", "올리브영", "oliveyoung", "오늘의집", "마켓컬리", "뷰티컬리", "kurly", "지그재그", "zigzag",
        "에이블리", "ably", "w컨셉", "wconcept", "11번가", "11st", "g마켓", "지마켓", "gmarket", "옥션", "auction",
        "ssg", "신세계몰", "이마트몰", "롯데온", "lotteon", "kream", "솔드아웃", "번개장터", "중고나라",
        "예스24", "yes24", "aladin", "교보문고", "amazon", "aliexpress", "알리익스프레스", "temu", "테무",
        "ebay", "etsy", "다나와", "danawa", "에누리", "카카오톡선물하기", "톡딜", "텐바이텐", "10x10", "아이디어스", "idus",
    ]

    /// 주소에 든 이름 : 제목에 쓰는 한글 이름
    static let brands = [
        "nike": "나이키", "uniqlo": "유니클로", "apple": "애플", "ikea": "이케아", "adidas": "아디다스", "zara": "자라",
        "muji": "무인양품", "dyson": "다이슨", "samsung": "삼성", "newbalance": "뉴발란스", "daiso": "다이소",
        "hm": "에이치앤엠", "lego": "레고", "sony": "소니", "converse": "컨버스", "starbucks": "스타벅스",
        // 색상 · 상품명과 겹쳐 다른 사이트에서는 지우지 않는다.
        "kream": "크림", "daangn": "당근", "aladin": "알라딘", "amazon": "아마존", "kurly": "컬리",
    ]

    /// 이것만 있어도 쇼핑몰 이름으로 본다.
    static let storeWords: Set<String> = [
        "공식", "스토어", "온라인스토어", "공식스토어", "공식몰", "공식온라인몰", "온라인몰", "쇼핑몰", "공식홈페이지", "공식사이트",
        "store", "official", "셀렉트샵",
    ]

    /// 쇼핑몰 이름을 꾸미는 말
    static let modifiers: Set<String> = [
        "kr", "korea", "코리아", "한국", "대한민국", "온라인", "쇼핑", "몰", "사이트", "홈페이지", "online", "shop", "shopping",
        "com", "co", "www", "net", "app", "앱", "가격비교", "쇼핑포털", "신세계적", "라이프스타일", "슈퍼앱", "snkrs",
        "모든", "취향", "곁에", "감도", "깊은", "the", "us",
    ]
}
