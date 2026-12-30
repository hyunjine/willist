import Foundation
import Testing
@testable import Willist

@MainActor
struct SafariViewTests {
    @Test(arguments: ["https://nike.com", "http://nike.com", "HTTPS://nike.com"])
    func http_주소는_앱_안에서_연다(_ address: String) throws {
        #expect(SafariView.canOpen(try #require(URL(string: address))))
    }

    @Test(arguments: ["ftp://nike.com", "mailto:a@example.com", "musinsa://product/1", "nike.com"])
    func 그_외_주소는_앱_안에서_열지_않는다(_ address: String) throws {
        #expect(!SafariView.canOpen(try #require(URL(string: address))))
    }
}
