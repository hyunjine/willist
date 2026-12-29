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

    init(fetchImage: @escaping ImageFetcher = LinkImageFetcher.fetch) {
        self.fetchImage = fetchImage
    }

    /// 기존 썸네일을 비우고 한 번 가져온다. 바로 돌아오고, 작업은 화면이 닫혀도 이어진다.
    /// 새로 저장한 링크와 URL 을 고친 링크에 부른다.
    func refresh(_ item: WishItem) {
        guard let context = item.modelContext, !item.isDeleted else { return }
        let id = item.id
        let url = item.url
        item.thumbnail = nil
        try? context.save()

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
    }

    /// 지워진 모델의 속성을 읽으면 크래시가 나므로, 들고 있던 객체 대신 저장소에서 다시 찾는다.
    private func store(_ thumbnail: Data, id: UUID, url: URL, in context: ModelContext) {
        let descriptor = FetchDescriptor<WishItem>(predicate: #Predicate { $0.id == id })
        guard let item = try? context.fetch(descriptor).first, !item.isDeleted, item.url == url else { return }
        item.thumbnail = thumbnail
        try? context.save()
    }
}
