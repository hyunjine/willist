import SwiftData
import SwiftUI

/// 홈: 카테고리 목록.
struct HomeView: View {
    @Query(sort: \WishCategory.createdAt, animation: .default) private var categories: [WishCategory]
    @Environment(\.modelContext) private var modelContext
    @State private var isAdding = false
    @State private var renaming: WishCategory?
    @State private var deletion: CategoryDeletion?
    @State private var isConfirmingDeletion = false
    @State private var isSaveFailed = false

    var body: some View {
        NavigationStack {
            List(categories) { category in
                NavigationLink(value: category) {
                    CategoryRow(category: category)
                }
                .contextMenu {
                    Button("이름 수정", systemImage: "pencil") { renaming = category }
                    Button("삭제", systemImage: "trash", role: .destructive) {
                        deletion = CategoryDeletion(category)
                        isConfirmingDeletion = true
                    }
                }
            }
            .environment(\.defaultMinListRowHeight, 52)
            // 빈 목록은 기본 배경이 흰색이라 직접 깐다
            .scrollContentBackground(.hidden)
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

/// 카테고리 한 줄: 이름과 구입 예정 링크 수.
private struct CategoryRow: View {
    let category: WishCategory

    var body: some View {
        let count = category.items.count { !$0.isPurchased }
        HStack(spacing: 12) {
            Text(category.name)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(count, format: .number)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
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
