import Foundation
import Observation
import SwiftData

/// 링크 페이지의 대표 이미지를 가져와 링크에 저장한다.
@Observable
final class ThumbnailService {
    /// 페이지 주소로 대표 이미지 원본을 가져온다. 대표 이미지가 없으면 nil.
    typealias ImageFetcher = (URL) async throws -> Data?

    private struct Request {
        let token: UUID
        let task: Task<Void, Never>
    }

    @ObservationIgnored private let fetchImage: ImageFetcher
    /// 링크마다 가장 최근 요청 하나만 남긴다.
    @ObservationIgnored private var requests: [UUID: Request] = [:]
    @ObservationIgnored private var isResuming = false

    init(fetchImage: @escaping ImageFetcher = LinkImageFetcher.fetch) {
        self.fetchImage = fetchImage
    }

    /// 기존 썸네일을 비우고 한 번 가져온다. 바로 돌아오고, 작업은 화면이 닫혀도 이어진다.
    /// 새로 저장한 링크와 URL 을 고친 링크에 부른다.
    func refresh(_ item: WishItem) {
        guard let context = item.modelContext, !item.isDeleted else { return }
        item.thumbnail = nil
        try? context.save()
        load(item, in: context)
    }

    /// 공유 확장이 썸네일을 가져오지 못한 링크를 하나씩, 한 번만 더 가져온다.
    /// 결과와 관계없이 목록에서 뺀다. 끝나기 전에 앱이 꺼지면 목록에 남아 다음에 이어진다.
    func resume(_ pending: PendingThumbnails, in context: ModelContext) {
        guard !isResuming else { return }
        isResuming = true
        Task {
            defer { isResuming = false }
            var handled: Set<UUID> = []
            // 가져오는 사이 확장이 더 넣은 링크도 이어서 처리한다.
            while let id = pending.ids.first(where: { !handled.contains($0) }) {
                handled.insert(id)
                // 저장소를 읽지 못한 것을 지워진 링크로 여기지 않는다.
                guard let found = try? context.fetch(Self.descriptor(id)) else { continue }
                // 이미 가져오는 중이면 (주소를 고친 경우) 그 요청에 맡긴다.
                if let item = found.first, !item.isDeleted, item.thumbnail == nil, requests[id] == nil {
                    await load(item, in: context).value
                }
                pending.remove(id)
            }
        }
    }

    @discardableResult
    private func load(_ item: WishItem, in context: ModelContext) -> Task<Void, Never> {
        let id = item.id
        let url = item.url
        requests[id]?.task.cancel()
        let token = UUID()
        let task = Task {
            let image = try? await fetchImage(url)
            var thumbnail: Data?
            if let image, !Task.isCancelled { thumbnail = await ThumbnailImage.make(from: image) }
            // 더 새로운 요청이 시작됐으면 결과를 버린다.
            guard requests[id]?.token == token else { return }
            requests[id] = nil
            if let thumbnail { store(thumbnail, id: id, url: url, in: context) }
        }
        requests[id] = Request(token: token, task: task)
        return task
    }

    /// 지워진 모델의 속성을 읽으면 크래시가 나므로, 들고 있던 객체 대신 저장소에서 다시 찾는다.
    private func store(_ thumbnail: Data, id: UUID, url: URL, in context: ModelContext) {
        guard let item = try? context.fetch(Self.descriptor(id)).first, !item.isDeleted, item.url == url else { return }
        item.thumbnail = thumbnail
        try? context.save()
    }

    private static func descriptor(_ id: UUID) -> FetchDescriptor<WishItem> {
        FetchDescriptor(predicate: #Predicate { $0.id == id })
    }
}
