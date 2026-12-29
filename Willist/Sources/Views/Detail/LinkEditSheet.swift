import SwiftData
import SwiftUI

/// 링크 추가 · 수정 시트.
struct LinkEditSheet: View {
    enum Mode {
        case add(WishCategory)
        case edit(WishItem)
    }

    private enum Field { case url, title }

    let mode: Mode

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(ClipboardLinkService.self) private var clipboard
    @Environment(ThumbnailService.self) private var thumbnails

    @State private var draft: LinkDraft
    @State private var suggester = NameSuggestionModel()
    @State private var isSaved = false
    @State private var isSaveFailed = false
    @FocusState private var focus: Field?

    init(mode: Mode) {
        self.mode = mode
        switch mode {
        case .add: _draft = State(initialValue: LinkDraft())
        case .edit(let item): _draft = State(initialValue: LinkDraft(item: item))
        }
    }

    private var isAdding: Bool {
        if case .add = mode { true } else { false }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    urlField
                    titleField
                    if let name = suggester.suggestion {
                        NameSuggestionRow(name: name) {
                            if draft.title == nil { draft.titleText = name }
                        }
                    }
                } footer: {
                    Text(draft.guide)
                }
                .listRowBackground(Color(.secondarySystemBackground))
            }
            .scrollContentBackground(.hidden)
            .contentMargins(.top, 8, for: .scrollContent)
            .background(Color(.systemBackground))
            .glassNavigationTitle(isAdding ? "링크 추가" : "링크 수정")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장", action: save)
                        .buttonStyle(.glassProminent)
                        .disabled(draft.url == nil)
                }
            }
        }
        .presentationDragIndicator(.visible)
        .defaultFocus($focus, isAdding ? .url : .title)
        .saveFailureAlert(isPresented: $isSaveFailed)
        .onChange(of: draft.url, initial: true) { updateSuggestion() }
        .onChange(of: draft.title == nil) { updateSuggestion() }
        .onChange(of: focus) { updateSuggestion() }
        .onDisappear { suggester.cancel() }
        .task {
            if draft.title == nil { suggester.prewarm() }
            focus = isAdding ? .url : .title
            guard isAdding, let link = await clipboard.linkForAutofill(), !Task.isCancelled else { return }
            draft.autofill(link)
        }
    }

    private var urlField: some View {
        HStack {
            TextField("URL", text: $draft.urlText)
                .keyboardType(.URL)
                .textContentType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .focused($focus, equals: .url)
                .onSubmit { focus = .title }
                .accessibilityLabel("URL")
            if focus == .url, !draft.urlText.isEmpty {
                clearButton("URL 지우기") { draft.urlText = "" }
            }
        }
    }

    private var titleField: some View {
        HStack {
            TextField("이름 (선택)", text: $draft.titleText)
                .submitLabel(.done)
                .focused($focus, equals: .title)
                .onSubmit { if draft.url == nil { focus = .url } else { save() } }
                .accessibilityLabel("이름 (선택)")
            if focus == .title, !draft.titleText.isEmpty {
                clearButton("이름 지우기") { draft.titleText = "" }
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

    /// 주소를 입력하는 중이면 멈출 때까지 기다렸다가, 아니면 바로 추천을 찾는다.
    private func updateSuggestion() {
        suggester.update(
            url: draft.url, isNameEmpty: draft.title == nil, isTyping: draft.isTypingURL && focus == .url
        )
    }

    private func save() {
        // 시트가 닫히는 동안 다시 눌러도 한 번만 저장한다.
        guard !isSaved, draft.url != nil else { return }
        do {
            switch mode {
            case .add(let category):
                guard let item = draft.makeItem(in: category) else { return }
                modelContext.insert(item)
                try modelContext.saveOrRollback()
                if let url = draft.autofilledURL { clipboard.markSaved(url) }
                thumbnails.refresh(item)
            case .edit(let item):
                let isURLChanged = draft.apply(to: item)
                try modelContext.saveOrRollback()
                if isURLChanged { thumbnails.refresh(item) }
            }
            isSaved = true
            dismiss()
        } catch {
            isSaveFailed = true
        }
    }
}
