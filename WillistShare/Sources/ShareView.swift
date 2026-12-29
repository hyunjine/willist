import SwiftUI

/// 공유한 링크를 카테고리에 저장하는 화면.
struct ShareView: View {
    private enum Field { case categoryName, title }

    @State private var model: ShareSaveModel
    @FocusState private var focus: Field?

    private let loadContent: () async -> SharedContent
    private let close: () -> Void

    /// - Parameter close: 창을 닫고 보던 화면으로 돌아간다.
    init(model: ShareSaveModel, loadContent: @escaping () async -> SharedContent, close: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.loadContent = loadContent
        self.close = close
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SharedLinkRow(link: model.link, thumbnail: model.thumbnailData)
                        .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                }
                .listRowBackground(Color(.secondarySystemBackground))
                // 링크가 없으면 저장할 수 없어 입력 칸도 보여주지 않는다.
                if model.link != .missing {
                    Section {
                        fields
                    } footer: {
                        Text(model.guide)
                    }
                    .listRowBackground(Color(.secondarySystemBackground))
                }
            }
            .listSectionSpacing(8)
            .scrollContentBackground(.hidden)
            .contentMargins(.top, 8, for: .scrollContent)
            .background(Color(.systemBackground))
            .glassNavigationTitle("willist")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기", systemImage: "xmark", action: close)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장", action: save)
                        .buttonStyle(.glassProminent)
                        .disabled(!model.canSave)
                }
            }
        }
        .overlay(alignment: .top) { grabber }
        .saveFailureAlert(isPresented: $model.isSaveFailed)
        .onChange(of: model.selection) { _, selection in
            focus = selection == .new ? .categoryName : .title
        }
        .task {
            model.prepare()
            model.receive(await loadContent())
            if model.url != nil { focus = model.selection == .new ? .categoryName : .title }
        }
        .task(id: model.url) { await model.loadThumbnail() }
        .onDisappear { model.stop() }
    }

    /// 시스템이 띄우는 창이라 `presentationDragIndicator` 가 듣지 않아 같은 모양을 그린다.
    private var grabber: some View {
        Capsule()
            .fill(Color(.tertiaryLabel))
            .frame(width: 36, height: 5)
            .padding(.top, 5)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var fields: some View {
        categoryPicker
        if model.selection == .new { categoryNameField }
        titleField
        if let name = model.suggestion {
            NameSuggestionRow(name: name) { model.applySuggestion() }
        }
    }

    private var categoryPicker: some View {
        Picker(selection: $model.selection) {
            ForEach(model.categories) { category in
                Text(category.name).tag(ShareSaveModel.Selection?.some(.category(category.id)))
            }
            Label("새 카테고리", systemImage: "plus").tag(ShareSaveModel.Selection?.some(.new))
        } label: {
            Text("카테고리")
        } currentValueLabel: {
            Text(selectedName)
        }
        .pickerStyle(.menu)
        .tint(.secondary)
        .disabled(model.selection == nil)
    }

    private var selectedName: String {
        switch model.selection {
        case .category(let id): model.categories.first { $0.id == id }?.name ?? ""
        case .new: "새 카테고리"
        case nil: ""
        }
    }

    private var categoryNameField: some View {
        HStack {
            TextField("카테고리 이름", text: $model.categoryName)
                .submitLabel(.next)
                .focused($focus, equals: .categoryName)
                .onSubmit { focus = .title }
                .onChange(of: model.categoryName) { old, new in
                    let limited = CategoryNameInput.limit(old: old, new: new)
                    if limited != new { model.categoryName = limited }
                }
            if focus == .categoryName, !model.categoryName.isEmpty {
                clearButton("카테고리 이름 지우기") { model.categoryName = "" }
            }
        }
    }

    private var titleField: some View {
        HStack {
            TextField("이름 (선택)", text: $model.titleText)
                .submitLabel(.done)
                .focused($focus, equals: .title)
                .onSubmit(submitTitle)
                .accessibilityLabel("이름 (선택)")
            if focus == .title, !model.titleText.isEmpty {
                clearButton("이름 지우기") { model.titleText = "" }
            }
        }
    }

    private func clearButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
                .foregroundStyle(.tertiary)
                .padding(12)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(-12)
        .accessibilityLabel(label)
    }

    private func submitTitle() {
        if model.canSave { save() } else if model.selection == .new { focus = .categoryName }
    }

    private func save() {
        if model.save() { close() }
    }
}

#if DEBUG
#Preview("카테고리 없음") {
    ShareView(
        model: ShareSaveModel(openStore: { .willist(inMemory: true) }, defaults: nil),
        loadContent: { SharedContent(urls: [URL(string: "https://example.com/item")!], texts: ["에어포스 1 '07 로우 화이트"]) },
        close: {}
    )
}

#Preview("링크 없음") {
    ShareView(
        model: ShareSaveModel(openStore: { .willist(inMemory: true) }, defaults: nil),
        loadContent: { SharedContent(urls: [], texts: ["링크가 없는 글자"]) },
        close: {}
    )
}
#endif
