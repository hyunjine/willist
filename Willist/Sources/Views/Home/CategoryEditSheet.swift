import SwiftData
import SwiftUI

/// 카테고리 추가 · 이름 수정 시트. (구현: #8)
struct CategoryEditSheet: View {
    enum Mode {
        case add
        case rename(WishCategory)
    }

    let mode: Mode

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var name: String
    @FocusState private var isFocused: Bool

    init(mode: Mode) {
        self.mode = mode
        switch mode {
        case .add: _name = State(initialValue: "")
        case .rename(let category): _name = State(initialValue: category.name)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    nameField
                    Text("옷, 전자기기처럼 묶고 싶은 이름을 20자 안으로 적어 주세요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 16)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .background(Color(.systemBackground))
            .glassNavigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장", action: save)
                        .buttonStyle(.glassProminent)
                        .disabled(CategoryName.normalize(name) == nil)
                }
            }
        }
        .presentationDragIndicator(.visible)
        .onAppear { isFocused = true }
    }

    private var title: String {
        switch mode {
        case .add: "새 카테고리"
        case .rename: "이름 수정"
        }
    }

    private var nameField: some View {
        HStack(spacing: 0) {
            TextField("카테고리 이름", text: $name)
                .focused($isFocused)
                .submitLabel(.done)
                .onSubmit(save)
                .onChange(of: name) { old, new in
                    let limited = CategoryNameInput.limit(old: old, new: new)
                    if limited != new { name = limited }
                }
                .padding(.leading, 16)
                .frame(minHeight: 52)
            if !name.isEmpty {
                Button("지우기", systemImage: "xmark.circle.fill") {
                    name = ""
                    isFocused = true
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(.tertiary)
                .frame(width: 52, height: 52)
                .contentShape(.rect)
            }
        }
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 26))
    }

    private func save() {
        guard let name = CategoryName.normalize(name) else {
            // 완료 키를 누르면 키보드가 내려가므로 다시 올린다
            isFocused = true
            return
        }
        switch mode {
        case .add: modelContext.insert(WishCategory(name: name))
        case .rename(let category): category.name = name
        }
        // 실패해도 변경은 남아 있고 자동 저장이 다시 시도한다
        try? modelContext.save()
        dismiss()
    }
}

#if DEBUG
#Preview("추가") {
    CategoryEditSheet(mode: .add)
        .modelContainer(.willist(inMemory: true))
}
#endif
