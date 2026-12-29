import Foundation
import SwiftData

/// 카테고리에 저장한 링크 한 건.
@Model
final class WishItem {
    @Attribute(.unique) var id: UUID
    var category: WishCategory?
    /// https 보정을 거친 주소
    var url: URL
    /// 이름. 없으면 화면에서 링크 주소를 대신 보여준다.
    var title: String?
    var createdAt: Date
    /// 구입한 날짜. 값이 없으면 구입 예정.
    var purchasedAt: Date?
    /// 작게 줄인 썸네일 이미지. 없으면 기본 아이콘을 보여준다.
    @Attribute(.externalStorage) var thumbnail: Data?

    init(
        id: UUID = UUID(),
        category: WishCategory? = nil,
        url: URL,
        title: String? = nil,
        createdAt: Date = .now,
        purchasedAt: Date? = nil,
        thumbnail: Data? = nil
    ) {
        self.id = id
        self.category = category
        self.url = url
        self.title = title
        self.createdAt = createdAt
        self.purchasedAt = purchasedAt
        self.thumbnail = thumbnail
    }

    var isPurchased: Bool { purchasedAt != nil }

    /// 구입 체크를 바꾼다. 체크하면 구입한 날짜를 남기고, 풀면 지운다.
    func togglePurchased(now: Date = .now) {
        purchasedAt = isPurchased ? nil : now
    }
}
