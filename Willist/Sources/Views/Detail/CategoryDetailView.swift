import SwiftUI

/// 카테고리 상세: 구입 예정 · 구입 완료 링크. (구현: #10)
struct CategoryDetailView: View {
    let category: WishCategory

    var body: some View { Text(category.name) }
}
