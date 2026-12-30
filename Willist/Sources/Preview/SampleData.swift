#if DEBUG
import Foundation
import SwiftData

/// 프리뷰 · 시뮬레이터 확인용 샘플 데이터 (디자인 A2 · B2 와 같은 내용).
/// 앱을 `-sampleData YES` 로 실행하면 메모리 저장소에 이 데이터를 넣고 시작한다.
enum SampleData {
    static func container() -> ModelContainer {
        let container = ModelContainer.willist(inMemory: true)
        insert(into: container.mainContext)
        return container
    }

    static func insert(into context: ModelContext) {
        let samples: [(name: String, count: Int, emojis: String, tint: CategoryThumbnail.Tint)] = [
            ("옷", 0, "👕👖🧢", .blue), ("전자기기", 2, "🎧💻📱", .purple), ("책", 5, "📚🔖✏️", .yellow),
            ("주방용품", 1, "🍳🔪🥣", .orange), ("캠핑", 0, "🏕️🔥🎒", .green),
        ]
        for (index, (name, count, emojis, tint)) in samples.enumerated() {
            let category = WishCategory(name: name, createdAt: day(2026, 9, index + 1))
            category.thumbnail = CategoryThumbnail(emojis: emojis, tint: tint)
            context.insert(category)
            for number in 0..<count {
                add(to: category, context, "https://example.com/\(index)/\(number)", "\(name) \(number + 1)", day(2026, 10, number + 1))
            }
            if name == "옷" { insertClothes(into: category, context) }
        }
    }

    private static func insertClothes(into category: WishCategory, _ context: ModelContext) {
        add(to: category, context, "https://nike.com/kr/t/air-force-1-07", "에어포스 1 '07 로우 화이트", day(2026, 12, 20))
        add(to: category, context, "https://smartstore.naver.com/atelier/products/5012849302", nil, day(2026, 12, 14))
        add(to: category, context, "https://29cm.co.kr/products/1", "헤비 코튼 후드 집업", day(2026, 11, 30))
        add(to: category, context, "https://musinsa.com/products/3857421", "울 블렌드 싱글 코트", day(2026, 11, 2), day(2026, 12, 24))
        add(to: category, context, "https://uniqlo.com/products/2", "메리노 울 머플러", day(2026, 10, 18), day(2026, 11, 5))
    }

    private static func add(
        to category: WishCategory, _ context: ModelContext, _ url: String,
        _ title: String?, _ createdAt: Date, _ purchasedAt: Date? = nil
    ) {
        context.insert(WishItem(category: category, url: URL(string: url)!, title: title, createdAt: createdAt, purchasedAt: purchasedAt))
    }

    private static func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }
}
#endif
