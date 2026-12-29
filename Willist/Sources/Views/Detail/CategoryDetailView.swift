import SwiftData
import SwiftUI

/// 카테고리 상세: 구입 예정 · 구입 완료 링크.
struct CategoryDetailView: View {
    let category: WishCategory

    /// 이 카테고리의 링크. `category.items` 로는 공유 확장이 이미 있는 링크에 저장한 값(썸네일 등)이
    /// 화면에 반영되지 않는다. `@Query` 는 다른 프로세스가 저장해도 다시 읽는다.
    @Query private var items: [WishItem]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var editing: EditTarget?
    @State private var browsing: BrowserLink?
    @State private var isSaveFailed = false

    init(category: WishCategory) {
        self.category = category
        let id = category.persistentModelID
        _items = Query(filter: #Predicate { $0.category?.persistentModelID == id }, animation: .default)
    }

    var body: some View {
        // 화면이 떠 있는 동안 카테고리가 지워지면 모델을 더 읽지 않고 닫는다.
        if category.isDeleted || category.modelContext == nil {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()
                .onAppear { dismiss() }
        } else {
            content
        }
    }

    private var content: some View {
        let pending = items.pending
        let purchased = items.purchased
        return List {
            section("구입 예정", pending)
            section("구입 완료", purchased)
        }
        // 섹션이 하나도 없으면 List 가 흰 배경으로 바뀌어 스타일과 배경을 못 박는다.
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color(.systemGroupedBackground))
        .overlay {
            if pending.isEmpty && purchased.isEmpty {
                EmptyStateView(
                    systemImage: "link",
                    title: "저장한 링크가 없어요",
                    description: "사고 싶은 물건의 링크를 추가해 보세요.",
                    buttonTitle: "링크 추가",
                    action: addLink
                )
                // 큰 제목 높이만큼 올려 화면 가운데로 보이게 한다.
                .padding(.bottom, 78)
            }
        }
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("링크 추가", systemImage: "plus", action: addLink)
                    .buttonStyle(.glassProminent)
            }
        }
        .sheet(item: $editing) { LinkEditSheet(mode: $0.mode) }
        .fullScreenCover(item: $browsing) { SafariView(url: $0.url).ignoresSafeArea() }
        .saveFailureAlert(isPresented: $isSaveFailed)
    }

    @ViewBuilder private func section(_ title: String, _ items: [WishItem]) -> some View {
        if !items.isEmpty {
            Section("\(title) \(items.count)") {
                ForEach(items) { row($0) }
            }
        }
    }

    private func row(_ item: WishItem) -> some View {
        WishItemRow(item: item, onToggle: { toggle(item) }, onOpen: { open(item.url) })
            .contextMenu {
                Button("수정", systemImage: "pencil") { editing = .item(item) }
                Button("삭제", systemImage: "trash", role: .destructive) { delete(item) }
            }
            .swipeActions(edge: .trailing) {
                Button("삭제", systemImage: "trash", role: .destructive) { delete(item) }
            }
    }

    // MARK: - 동작

    private func addLink() { editing = .new(category) }

    private func toggle(_ item: WishItem) {
        withAnimation {
            item.togglePurchased()
            save()
        }
    }

    private func delete(_ item: WishItem) {
        withAnimation {
            modelContext.delete(item)
            save()
        }
    }

    /// 앱이 바로 종료돼도 남도록 자동 저장을 기다리지 않는다.
    private func save() {
        do { try modelContext.saveOrRollback() } catch { isSaveFailed = true }
    }

    private func open(_ url: URL) {
        if SafariView.canOpen(url) {
            browsing = BrowserLink(url: url)
        } else {
            openURL(url)
        }
    }
}

/// 링크 시트의 대상
private enum EditTarget: Identifiable {
    case new(WishCategory)
    case item(WishItem)

    var id: PersistentIdentifier {
        switch self {
        case .new(let category): category.persistentModelID
        case .item(let item): item.persistentModelID
        }
    }

    var mode: LinkEditSheet.Mode {
        switch self {
        case .new(let category): .add(category)
        case .item(let item): .edit(item)
        }
    }
}

private struct BrowserLink: Identifiable {
    let id = UUID()
    let url: URL
}
