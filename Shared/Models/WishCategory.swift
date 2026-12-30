import Foundation
import SwiftData

/// 링크를 묶는 카테고리. 지우면 안에 든 링크도 함께 지워진다.
@Model
final class WishCategory {
    @Attribute(.unique) var id: UUID
    var name: String
    var createdAt: Date
    /// 썸네일에 그릴 이모지 3개를 이어 붙인 글자. 아직 만들지 않았으면 nil.
    var emojis: String?
    /// 썸네일 배경색 이름. 아직 만들지 않았으면 nil.
    var tint: String?

    @Relationship(deleteRule: .cascade, inverse: \WishItem.category)
    var items: [WishItem] = []

    init(id: UUID = UUID(), name: String, createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
    }
}

nonisolated extension [WishItem] {
    /// 구입 예정 링크. 최근에 추가한 것이 위.
    var pending: [WishItem] {
        filter { !$0.isPurchased }.sorted { $0.createdAt > $1.createdAt }
    }

    /// 구입 완료 링크. 최근에 구입한 것이 위.
    var purchased: [WishItem] {
        filter(\.isPurchased)
            .sorted { ($0.purchasedAt ?? .distantPast) > ($1.purchasedAt ?? .distantPast) }
    }
}
