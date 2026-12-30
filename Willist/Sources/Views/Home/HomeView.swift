import SwiftData
import SwiftUI

/// 홈: 카테고리를 2열 그리드로 보여 준다.
struct HomeView: View {
    @Query(sort: \WishCategory.createdAt, animation: .default) private var categories: [WishCategory]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(CategoryThumbnailService.self) private var thumbnails
    /// 모든 카드의 너비가 같다. 길게 누를 때 뜨는 미리보기를 같은 크기로 그린다.
    @State private var cardWidth: CGFloat?
    @State private var isAdding = false
    @State private var renaming: WishCategory?
    @State private var deletion: CategoryDeletion?
    @State private var isConfirmingDeletion = false
    @State private var isSaveFailed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 20) {
                    ForEach(categories) { card($0) }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
            .background(Color(.systemGroupedBackground))
            .scrollDisabled(categories.isEmpty)
            .overlay {
                if categories.isEmpty {
                    // 글자가 아주 크면 스크롤로 보여 준다
                    ViewThatFits(in: .vertical) {
                        emptyState
                        ScrollView { emptyState }
                    }
                }
            }
            .navigationTitle("willist")
            .toolbarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("카테고리 추가", systemImage: "plus") { isAdding = true }
                        .buttonStyle(.glassProminent)
                }
            }
            .navigationDestination(for: WishCategory.self) { CategoryDetailView(category: $0) }
            .sheet(isPresented: $isAdding) { CategoryEditSheet(mode: .add) }
            .sheet(item: $renaming) { CategoryEditSheet(mode: .rename($0)) }
            .alert(deletion?.title ?? "", isPresented: $isConfirmingDeletion, presenting: deletion) { deletion in
                Button("취소", role: .cancel) {}
                Button("삭제", role: .destructive) { delete(deletion.category) }
            } message: { deletion in
                Text(deletion.message)
            }
            .saveFailureAlert(isPresented: $isSaveFailed)
        }
    }

    /// 글자가 아주 크면 이름이 잘리지 않게 한 줄에 하나씩 보여 준다.
    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        return Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: count)
    }

    private func card(_ category: WishCategory) -> some View {
        let card = CategoryCard(category: category, isGenerating: thumbnails.generating.contains(category.id))
        return NavigationLink(value: category) { card }
            .buttonStyle(.plain)
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { cardWidth = $0 }
            .contextMenu {
                Button("이름 수정", systemImage: "pencil") { renaming = category }
                Button("삭제", systemImage: "trash", role: .destructive) {
                    deletion = CategoryDeletion(category)
                    isConfirmingDeletion = true
                }
            } preview: {
                card
                    .frame(width: cardWidth)
                    .padding(8)
                    .background(Color(.secondarySystemGroupedBackground))
            }
            .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    private func delete(_ category: WishCategory) {
        modelContext.delete(category)
        do { try modelContext.saveOrRollback() } catch { isSaveFailed = true }
    }

    private var emptyState: some View {
        EmptyStateView(
            systemImage: "bag",
            title: "아직 카테고리가 없어요",
            description: "옷, 전자기기처럼 사고 싶은 것을 묶을 카테고리를 만들어 보세요.",
            buttonTitle: "카테고리 추가"
        ) { isAdding = true }
    }
}

/// 카테고리 한 칸: 썸네일, 이름, 구입 예정 링크 수.
private struct CategoryCard: View {
    let category: WishCategory
    let isGenerating: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let count = category.items.count { !$0.isPurchased }
        VStack(alignment: .leading, spacing: 8) {
            CategoryThumbnailView(thumbnail: category.thumbnail, isGenerating: isGenerating)
            VStack(alignment: .leading, spacing: 0) {
                Text(category.name)
                Text("구입 예정 \(count)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            .padding(.horizontal, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(category.name), 구입 예정 \(count)개")
    }
}

#if DEBUG
#Preview("목록") {
    HomeView()
        .modelContainer(SampleData.container())
        .environment(ClipboardLinkService())
        .environment(ThumbnailService())
        .environment(CategoryThumbnailService())
}

#Preview("빈 상태") {
    HomeView()
        .modelContainer(.willist(inMemory: true))
        .environment(ClipboardLinkService())
        .environment(ThumbnailService())
        .environment(CategoryThumbnailService())
}
#endif
