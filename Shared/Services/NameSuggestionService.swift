import Foundation

/// 링크에 붙일 이름을 추천한다. 링크 시트와 공유 확장이 함께 쓴다.
///
///     .task(id: url) {
///         suggestion = nil
///         guard let url else { return }
///         for await name in service.suggestions(for: url) { suggestion = name }
///     }
final class NameSuggestionService {
    /// 페이지 제목을 가져온다. 제목이 없으면 nil.
    typealias TitleFetcher = (URL) async throws -> String?

    /// 이보다 짧은 이름은 더 다듬지 않는다.
    private static let refineThreshold = 15

    private let fetchTitle: TitleFetcher
    private let refiner: any NameRefining
    private let titleTimeout: Duration
    private let refineTimeout: Duration

    init(
        fetchTitle: @escaping TitleFetcher = LinkTitleFetcher.fetch,
        refiner: any NameRefining = OnDeviceNameRefiner(),
        titleTimeout: Duration = .seconds(10),
        refineTimeout: Duration = .seconds(3)
    ) {
        self.fetchTitle = fetchTitle
        self.refiner = refiner
        self.titleTimeout = titleTimeout
        self.refineTimeout = refineTimeout
    }

    /// 화면이 열릴 때 부르면 AI 추천이 빨라진다. 부르지 않아도 동작한다.
    func prewarm() {
        if refiner.isAvailable { refiner.prewarm() }
    }

    /// 추천 이름을 빠른 것부터 최대 두 번 내보낸다. 나중 것이 앞의 것을 대신한다.
    /// 추천할 이름이 없거나 실패하면 아무것도 내보내지 않고 끝난다. 받는 쪽 Task 를 취소하면 함께 멈춘다.
    /// - Parameter sharedText: 링크와 함께 공유된 글자. 상품명이 있으면 페이지에 접속하지 않는다.
    func suggestions(for url: URL, sharedText: String? = nil) -> AsyncStream<String> {
        let (stream, continuation) = AsyncStream.makeStream(of: String.self)
        let task = Task {
            await suggest(for: url, sharedText: sharedText) { continuation.yield($0) }
            continuation.finish()
        }
        continuation.onTermination = { _ in task.cancel() }
        return stream
    }

    private func suggest(for url: URL, sharedText: String?, yield: (String) -> Void) async {
        guard let name = await quickName(for: url, sharedText: sharedText), !Task.isCancelled else { return }
        yield(name)

        guard name.count > Self.refineThreshold, refiner.isAvailable else { return }
        let output = await firstResult(within: refineTimeout) { [refiner] in try await refiner.refine(name) }
        guard let output, !Task.isCancelled,
              let refined = RefinedNameValidator.validate(output, original: name, url: url) else { return }
        yield(refined)
    }

    private func quickName(for url: URL, sharedText: String?) async -> String? {
        if let sharedText, let name = ProductNameCleaner.name(fromSharedText: sharedText, url: url) { return name }
        // 제목을 기다리는 동안 AI 를 준비한다.
        prewarm()
        let title = await firstResult(within: titleTimeout) { [fetchTitle] in try await fetchTitle(url) }
        return title.flatMap { ProductNameCleaner.name(fromTitle: $0, url: url) }
    }

    /// 시간 안에 끝난 결과. 늦거나 실패하거나 취소되면 nil.
    /// TaskGroup 은 취소에 반응하지 않는 작업까지 기다리므로 쓰지 않는다.
    private func firstResult(
        within timeout: Duration, _ operation: @escaping () async throws -> String?
    ) async -> String? {
        let (stream, continuation) = AsyncStream.makeStream(of: String?.self)
        let work = Task { continuation.yield(try? await operation()) }
        let timer = Task {
            try? await Task.sleep(for: timeout)
            continuation.yield(nil)
        }
        defer {
            work.cancel()
            timer.cancel()
        }
        for await result in stream { return result }
        return nil
    }
}
