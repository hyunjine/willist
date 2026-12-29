import Foundation
import SwiftData

/// 링크를 묶는 카테고리. 지우면 안에 든 링크도 함께 지워진다.
@Model
final class WishCategory {
    @Attribute(.unique) var id: UUID
    var name: String
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \WishItem.category)
    var items: [WishItem] = []

    init(id: UUID = UUID(), name: String, createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
    }

    /// 구입 예정 링크. 최근에 추가한 것이 위.
    var pendingItems: [WishItem] {
        items.filter { !$0.isPurchased }.sorted { $0.createdAt > $1.createdAt }
    }

    /// 구입 완료 링크. 최근에 구입한 것이 위.
    var purchasedItems: [WishItem] {
        items.filter(\.isPurchased)
            .sorted { ($0.purchasedAt ?? .distantPast) > ($1.purchasedAt ?? .distantPast) }
    }
}
