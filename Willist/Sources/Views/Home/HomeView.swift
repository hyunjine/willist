import SwiftData
import SwiftUI

/// 홈: 카테고리 목록. (구현: #7 · #8 · #9)
struct HomeView: View {
    @Query(sort: \WishCategory.createdAt) private var categories: [WishCategory]

    var body: some View {
        NavigationStack {
            List(categories) { category in
                NavigationLink(category.name, value: category)
            }
            .navigationTitle("willist")
            .navigationDestination(for: WishCategory.self) { CategoryDetailView(category: $0) }
        }
    }
}
