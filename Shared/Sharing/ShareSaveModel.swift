import Foundation
import Observation
import OSLog
import SwiftData

/// 공유로 저장하는 창의 상태. 저장을 누르기 전까지 저장소를 바꾸지 않는다.
@Observable
final class ShareSaveModel {
    enum Link: Equatable {
        case loading
        case found(URL)
        case missing
    }

    enum Selection: Hashable {
        case category(UUID)
        case new
    }

    struct Category: Identifiable, Equatable {
        let id: UUID
        let name: String
    }

    private enum Thumbnail {
        case loading
        case image(Data)
        /// 대표 이미지가 없는 페이지. 다시 가져와도 없다.
        case none
        /// 여기서는 가져오지 못했다. 앱이 이어서 가져온다.
        case failed
    }

    static let lastCategoryKey = "share.lastCategoryID"

    private(set) var link = Link.loading
    private(set) var categories: [Category] = []
    /// 고른 카테고리. 저장소를 열지 못했으면 nil.
    var selection: Selection?
    var categoryName = ""
    var titleText = "" {
        didSet { updateSuggestion() }
    }
    var isSaveFailed = false
    private(set) var isSaved = false

    private var thumbnail = Thumbnail.loading

    @ObservationIgnored private var sharedText: String?
    @ObservationIgnored private var container: ModelContainer?
    @ObservationIgnored private let openStore: () throws -> ModelContainer
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private let suggester: NameSuggestionModel
    @ObservationIgnored private let fetchImage: ThumbnailService.ImageFetcher

    init(
        openStore: @escaping () throws -> ModelContainer = { try SharedStore.open() },
        defaults: UserDefaults? = UserDefaults(suiteName: SharedStore.appGroup),
        suggester: NameSuggestionModel = NameSuggestionModel(),
        fetchImage: @escaping ThumbnailService.ImageFetcher = LinkImageFetcher.fetch
    ) {
        self.openStore = openStore
        self.defaults = defaults
        self.suggester = suggester
        self.fetchImage = fetchImage
        if !loadCategories() { isSaveFailed = true }
    }

    // MARK: 화면에 보여줄 값

    var url: URL? {
        if case .found(let url) = link { url } else { nil }
    }

    var thumbnailData: Data? {
        if case .image(let data) = thumbnail { data } else { nil }
    }

    /// 저장할 이름. 비어 있으면 nil.
    var title: String? {
        let text = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// 추천 이름. 이름 칸이 비었을 때만 있다.
    var suggestion: String? { suggester.suggestion }

    var canSave: Bool {
        guard url != nil, !isSaved else { return false }
        return selection != .new || CategoryName.normalize(categoryName) != nil
    }

    var guide: String {
        selection == .new ? "새 카테고리를 만들고 링크를 바로 저장해요." : "이름을 비워두면 목록에 링크 주소를 대신 보여줘요."
    }

    // MARK: 불러오기

    func prepare() {
        suggester.prewarm()
    }

    func receive(_ content: SharedContent) {
        sharedText = content.text
        link = content.link.map(Link.found) ?? .missing
        updateSuggestion()
    }

    /// 창이 닫힐 때 부른다.
    func stop() {
        suggester.cancel()
    }

    func applySuggestion() {
        if let suggestion { titleText = suggestion }
    }

    func loadThumbnail() async {
        guard let url else { return }
        do {
            // LinkPresentation 이 긴 변 1024px 로 줄인 이미지를 준다.
            guard let image = try await fetchImage(url), let data = await ThumbnailImage.make(from: image) else {
                thumbnail = .none
                return
            }
            thumbnail = .image(data)
        } catch {
            thumbnail = .failed
        }
    }

    private func updateSuggestion() {
        suggester.update(url: url, sharedText: sharedText, isNameEmpty: title == nil)
    }

    // MARK: 저장

    /// 저장했으면 true. 실패하면 `isSaveFailed` 를 켜고 입력을 그대로 둔다. 저장한 뒤에는 다시 저장하지 않는다.
    func save() -> Bool {
        guard canSave, let url else { return false }
        guard let selection else {
            // 저장소를 이제 열었으면 어디에 저장할지 먼저 보여준다.
            if !loadCategories() { isSaveFailed = true }
            return false
        }
        do {
            guard let container else { return false }
            // 창이 떠 있는 동안 앱에서 바뀐 내용이 보이도록 새로 읽는다.
            let context = ModelContext(container)
            guard let category = try category(for: selection, in: context) else {
                _ = loadCategories()
                isSaveFailed = true
                return false
            }
            let item = WishItem(url: url, title: title, thumbnail: thumbnailData)
            context.insert(item)
            item.category = category
            try context.saveOrRollback()
            finish(itemID: item.id, categoryID: category.id)
            return true
        } catch {
            log(error)
            isSaveFailed = true
            return false
        }
    }

    /// 저장할 카테고리. 고른 것이 그 사이 지워졌으면 nil.
    private func category(for selection: Selection, in context: ModelContext) throws -> WishCategory? {
        switch selection {
        case .category(let id):
            return try context.fetch(FetchDescriptor<WishCategory>(predicate: #Predicate { $0.id == id })).first
        case .new:
            guard let name = CategoryName.normalize(categoryName) else { return nil }
            let category = WishCategory(name: name)
            context.insert(category)
            return category
        }
    }

    private func finish(itemID: UUID, categoryID: UUID) {
        isSaved = true
        defaults?.set(categoryID.uuidString, forKey: Self.lastCategoryKey)
        switch thumbnail {
        case .loading, .failed: defaults.map(PendingThumbnails.init)?.add(itemID)
        case .image, .none: break
        }
    }

    /// 카테고리를 앱의 목록 순서로 읽고 기본값을 고른다.
    private func loadCategories() -> Bool {
        do {
            let container = try container ?? openStore()
            let descriptor = FetchDescriptor<WishCategory>(sortBy: [SortDescriptor(\.createdAt)])
            categories = try ModelContext(container).fetch(descriptor).map { Category(id: $0.id, name: $0.name) }
            self.container = container
        } catch {
            log(error)
            return false
        }
        let last = defaults?.string(forKey: Self.lastCategoryKey).flatMap(UUID.init)
        let category = categories.first { $0.id == last } ?? categories.first
        selection = category.map { .category($0.id) } ?? .new
        return true
    }

    private func log(_ error: any Error) {
        Logger(subsystem: "com.hyunjine.willist", category: "share").error("저장하지 못함: \(error)")
    }
}
