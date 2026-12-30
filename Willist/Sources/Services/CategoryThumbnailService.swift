import Foundation
import Observation
import SwiftData

/// 카테고리 이름을 보고 썸네일을 골라 저장한다.
/// 기기의 AI 로 고르고, 못 쓰거나 결과가 모자라면 단어 목록을 쓴다. 둘 다 안 되면 비워 둔다.
@Observable
final class CategoryThumbnailService {
    private struct Request {
        let token: UUID
        let task: Task<Void, Never>
    }

    /// AI 가 고르는 중인 카테고리
    private(set) var generating: Set<UUID> = []

    @ObservationIgnored private let picker: any CategoryThumbnailPicking
    @ObservationIgnored private let attempts: ThumbnailAttempts
    @ObservationIgnored private let timeout: Duration
    /// 카테고리마다 가장 최근 요청 하나만 남긴다.
    @ObservationIgnored private var requests: [UUID: Request] = [:]
    @ObservationIgnored private var isFilling = false

    init(
        picker: any CategoryThumbnailPicking = OnDeviceThumbnailPicker(),
        defaults: UserDefaults = .standard,
        timeout: Duration = .seconds(10)
    ) {
        self.picker = picker
        attempts = ThumbnailAttempts(defaults: defaults)
        self.timeout = timeout
    }

    /// 이름을 입력하는 화면이 열릴 때 부르면 AI 가 빨라진다. 부르지 않아도 동작한다.
    func prewarm() {
        if picker.isAvailable { picker.prewarm() }
    }

    /// 새로 만들거나 이름을 바꾼 카테고리의 썸네일을 고른다. 저장한 뒤에 부른다.
    /// 바로 돌아오고, 작업은 화면이 닫혀도 이어진다.
    func refresh(_ category: WishCategory) {
        guard let context = category.modelContext, !category.isDeleted else { return }
        start(category, in: context)
    }

    /// 썸네일이 없는 카테고리를 하나씩 채운다. 앱이 켜지거나 앞으로 돌아올 때 부른다.
    func fillMissing(in context: ModelContext) {
        guard !isFilling else { return }
        isFilling = true
        Task {
            defer { isFilling = false }
            var handled: Set<UUID> = []
            // AI 를 기다리는 사이 바뀔 수 있어 매번 새로 읽는다.
            while let missing = missing(in: context) {
                if handled.isEmpty { attempts.keep(missing.map(\.id)) }
                guard let category = missing.first(where: { !handled.contains($0.id) }) else { return }
                handled.insert(category.id)
                // 이미 고르는 중이면 그 요청에 맡긴다.
                guard requests[category.id] == nil else { continue }
                if attempts.canTry(category.id, name: category.name) {
                    await start(category, in: context)?.value
                } else {
                    store(CategoryWordList.thumbnail(for: category.name), id: category.id, name: category.name, in: context)
                }
            }
        }
    }

    /// AI 를 못 쓰면 단어 목록에서 바로 고르고 nil 을 돌려준다.
    @discardableResult
    private func start(_ category: WishCategory, in context: ModelContext) -> Task<Void, Never>? {
        let id = category.id
        let name = category.name
        requests.removeValue(forKey: id)?.task.cancel()
        guard picker.isAvailable else {
            generating.remove(id)
            store(CategoryWordList.thumbnail(for: name), id: id, name: name, in: context)
            return nil
        }
        let token = UUID()
        let task = Task {
            let choice = await firstResult(within: timeout) { [picker] in try await picker.pick(for: name) }
            // 이름이 또 바뀌어 새 요청이 시작됐으면 결과를 버린다.
            guard requests[id]?.token == token else { return }
            requests[id] = nil
            let thumbnail = Self.thumbnail(from: choice, name: name)
            if thumbnail == nil { attempts.record(id, name: name, isFinal: choice != nil) }
            store(thumbnail, id: id, name: name, in: context)
            generating.remove(id)
        }
        requests[id] = Request(token: token, task: task)
        generating.insert(id)
        return task
    }

    /// AI 가 고른 것 중 쓸 수 있는 것만 남기고, 3개가 안 되면 단어 목록에서 채운다.
    private static func thumbnail(from choice: CategoryThumbnailChoice?, name: String) -> CategoryThumbnail? {
        let listed = CategoryWordList.thumbnail(for: name)
        // 한 칸에 여러 개를 이어 쓴 것도 하나씩 나눈다. 낱말은 글자마다 걸러진다.
        let picked = CategoryThumbnail.usable((choice?.emojis ?? []).joined())
        guard !picked.isEmpty, let tint = choice.flatMap({ CategoryThumbnail.Tint(rawValue: $0.tint) }) ?? listed?.tint else {
            return listed
        }
        return CategoryThumbnail(emojis: picked + (listed?.emojis ?? []), tint: tint)
    }

    /// 지워진 모델의 속성을 읽으면 크래시가 나므로, 들고 있던 객체 대신 저장소에서 다시 찾는다.
    private func store(_ thumbnail: CategoryThumbnail?, id: UUID, name: String, in context: ModelContext) {
        guard let thumbnail,
              let category = try? context.fetch(FetchDescriptor<WishCategory>(predicate: #Predicate { $0.id == id })).first,
              !category.isDeleted, category.name == name else { return }
        category.thumbnail = thumbnail
        // 실패하면 비어 있는 채로 두고 다음에 다시 채운다.
        try? context.saveOrRollback()
    }

    /// 저장소를 읽지 못하면 nil.
    private func missing(in context: ModelContext) -> [WishCategory]? {
        let categories = try? context.fetch(FetchDescriptor<WishCategory>(sortBy: [SortDescriptor(\.createdAt)]))
        return categories?.filter { $0.thumbnail == nil }
    }
}

/// AI 로 골라 봤지만 썸네일을 만들지 못한 이름의 기록. 앱을 열 때마다 AI 를 다시 부르지 않게 한다.
/// AI 를 쓸 수 없어서 못 고른 것은 적지 않는다. 그래서 AI 가 준비되면 채워진다.
struct ThumbnailAttempts {
    static let limit = 3
    private static let key = "categoryThumbnail.attempts"

    let defaults: UserDefaults

    private var counts: [String: Int] {
        defaults.dictionary(forKey: Self.key) as? [String: Int] ?? [:]
    }

    func canTry(_ id: UUID, name: String) -> Bool {
        counts[key(id, name), default: 0] < Self.limit
    }

    /// - Parameter isFinal: 다시 해도 같은 결과라 더 시도하지 않는다. 늦거나 끊긴 것이면 몇 번 더 해 본다.
    func record(_ id: UUID, name: String, isFinal: Bool) {
        var counts = counts
        counts[key(id, name)] = isFinal ? Self.limit : counts[key(id, name), default: 0] + 1
        defaults.set(counts, forKey: Self.key)
    }

    /// 썸네일이 생겼거나 지워진 카테고리의 기록을 지운다.
    func keep(_ ids: [UUID]) {
        let ids = Set(ids.map(\.uuidString))
        let counts = counts
        let kept = counts.filter { ids.contains(String($0.key.prefix(36))) }
        if kept.count != counts.count { defaults.set(kept, forKey: Self.key) }
    }

    private func key(_ id: UUID, _ name: String) -> String { id.uuidString + name }
}
