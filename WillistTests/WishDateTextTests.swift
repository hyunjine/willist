import Foundation
import Testing
@testable import Willist

@MainActor
struct WishDateTextTests {
    private let seoul = TimeZone(identifier: "Asia/Seoul")!

    private func date(_ text: String) throws -> Date {
        try Date(text, strategy: .iso8601)
    }

    @Test func 추가한_날짜만_있으면_추가만_적는다() throws {
        let created = try date("2026-11-02T03:00:00Z")
        #expect(WishDateText.line(createdAt: created, purchasedAt: nil, timeZone: seoul) == "추가 2026. 11. 02.")
    }

    @Test func 구입한_날짜가_있으면_함께_적는다() throws {
        let line = WishDateText.line(
            createdAt: try date("2026-12-20T03:00:00Z"), purchasedAt: try date("2026-12-27T03:00:00Z"), timeZone: seoul
        )
        #expect(line == "추가 2026. 12. 20. · 구입 2026. 12. 27.")
    }

    @Test func 날짜는_시간대를_따른다() throws {
        let created = try date("2026-12-31T15:00:00Z")
        #expect(WishDateText.line(createdAt: created, purchasedAt: nil, timeZone: seoul) == "추가 2027. 01. 01.")
        #expect(WishDateText.line(createdAt: created, purchasedAt: nil, timeZone: .gmt) == "추가 2026. 12. 31.")
        #expect(WishDateText.line(createdAt: created, purchasedAt: nil)
            == WishDateText.line(createdAt: created, purchasedAt: nil, timeZone: .current))
    }
}
