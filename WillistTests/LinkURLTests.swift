import Foundation
import Testing
@testable import Willist

@MainActor
struct LinkURLTests {
    @Test(arguments: [
        ("  https://musinsa.com/products/1 \n", "https://musinsa.com/products/1"),
        ("musinsa.com", "https://musinsa.com"),
        ("http://a.com", "http://a.com"),
        ("HTTPS://A.com/Path", "https://a.com/Path"),
        ("localhost:3000", "https://localhost:3000"),
        ("example.com:8080/a", "https://example.com:8080/a"),
        ("192.168.0.1:80/a", "https://192.168.0.1:80/a"),
        ("http://[::1]:3000/a", "http://[::1]:3000/a"),
        ("a.com?u=https://b.com/1", "https://a.com?u=https://b.com/1"),
        ("a.com/#/x#y", "https://a.com/#/x%23y"),
        ("https://user:pw@a.com/", "https://user:pw@a.com/"),
    ])
    func 주소를_보정한다(input: String, expected: String) {
        #expect(LinkURL.normalize(input)?.absoluteString == expected)
    }

    @Test(arguments: [
        ("a.com/상품?q=가 나", "https://a.com/%EC%83%81%ED%92%88?q=%EA%B0%80%20%EB%82%98"),
        ("https://a.com/%ED%95%9C?x=%26", "https://a.com/%ED%95%9C?x=%26"),
        ("https://a.com/%ED%95%9C/한?y=[1]", "https://a.com/%ED%95%9C/%ED%95%9C?y=%5B1%5D"),
        ("https://a.com/100%/x", "https://a.com/100%25/x"),
        ("한글.한국/경로", "https://xn--bj0bj06e.xn--3e0b707e/%EA%B2%BD%EB%A1%9C"),
    ])
    func 한글은_인코딩하고_이미_인코딩된_부분은_그대로_둔다(input: String, expected: String) throws {
        let url = try #require(LinkURL.normalize(input))
        #expect(url.absoluteString == expected)
        #expect(LinkURL.normalize(url.absoluteString) == url)
    }

    @Test(arguments: [
        "", "   ", "abc", "hello world", "hello world.com", "ftp://a.com", "javascript:alert(1)",
        "mailto:a@b.com", "a@b.com", "tel:01012345678", "https://", "https:///a.com", "https:a.com",
        "https://a..com", ".com", "a.com.", "-a.com", "https://a.com:abc", "a.com:0", "a.com:70000",
        "3.14", "999.1.1.1", "https://[zz]", "a.com\nb.com", "https://?q=a.com", "안녕하세요",
    ])
    func 주소가_아니면_거부한다(input: String) {
        #expect(LinkURL.normalize(input) == nil)
    }

    @Test(arguments: [
        ("https://musinsa.com/products/1", "musinsa.com/products/1"),
        ("http://www.a.com/", "www.a.com"),
        ("https://a.com/b/", "a.com/b/"),
        ("https://a.com/?q=/", "a.com/?q=/"),
        ("https://a.com/%EC%83%81%ED%92%88%2F1%20a", "a.com/상품%2F1%20a"),
        ("https://a.com/%C7%D1", "a.com/%C7%D1"),
        ("https://a.com/%E2%80%AEx", "a.com/%E2%80%AEx"),
        ("https://xn--bj0bj06e.xn--3e0b707e:8080/", "한글.한국:8080"),
    ])
    func 표시_주소는_스킴을_빼고_한글을_푼다(input: String, expected: String) throws {
        #expect(LinkURL.displayAddress(try #require(URL(string: input))) == expected)
    }

    @Test(arguments: [
        ("https://www.musinsa.com/products/1", "musinsa.com"),
        ("https://smartstore.naver.com/a", "smartstore.naver.com"),
        ("https://m.www.a.com", "m.www.a.com"),
        ("https://www.com", "www.com"),
        ("https://xn--bj0bj06e.xn--3e0b707e", "한글.한국"),
    ])
    func 도메인은_앞의_www_만_뺀다(input: String, expected: String) throws {
        #expect(LinkURL.domain(try #require(URL(string: input))) == expected)
    }
}
