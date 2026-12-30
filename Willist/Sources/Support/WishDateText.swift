import Foundation

/// 링크 행의 날짜 줄.
enum WishDateText {
    /// "추가 2026. 12. 20." 또는 "추가 2026. 12. 20. · 구입 2026. 12. 27."
    static func line(createdAt: Date, purchasedAt: Date?) -> String {
        line(createdAt: createdAt, purchasedAt: purchasedAt, timeZone: .current)
    }

    static func line(createdAt: Date, purchasedAt: Date?, timeZone: TimeZone) -> String {
        let added = "추가 " + day(createdAt, timeZone)
        guard let purchasedAt else { return added }
        return added + " · 구입 " + day(purchasedAt, timeZone)
    }

    /// 기기 언어 · 달력 설정과 상관없이 그레고리력으로 적는다.
    private static func day(_ date: Date, _ timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d. %02d. %02d.", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
