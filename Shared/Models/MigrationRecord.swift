import Foundation
import SwiftData

/// 끝난 데이터 이전의 기록. 옮긴 데이터와 한 번에 저장해, 기록과 데이터가 어긋나지 않게 한다.
@Model
final class MigrationRecord {
    @Attribute(.unique) var name: String
    var completedAt: Date

    init(name: String, completedAt: Date = .now) {
        self.name = name
        self.completedAt = completedAt
    }
}
