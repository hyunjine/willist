import Foundation
import SwiftData
import Testing
@testable import Willist

@MainActor
final class PendingThumbnailsTests {
    private let suite = "PendingThumbnailsTests-\(UUID().uuidString)"
    private let defaults: UserDefaults
    private let pending: PendingThumbnails
    private let container = ModelContainer.willist(inMemory: true)
    private var context: ModelContext { container.mainContext }
    private let fetcher = Fetcher()
    private let service: ThumbnailService

    init() throws {
        defaults = try #require(UserDefaults(suiteName: suite))
        pending = PendingThumbnails(defaults: defaults)
        service = ThumbnailService(fetchImage: fetcher.fetch)
    }

    isolated deinit { defaults.removePersistentDomain(forName: suite) }

    /// 요청을 기록하고, `isHeld` 면 풀릴 때까지 응답을 미룬다.
    private final class Fetcher {
        var urls: [URL] = []
        var isHeld = false
        var result: Result<Data?, any Error> = .success(TestImage.png(400, 300))

        func fetch(_ url: URL) async throws -> Data? {
            urls.append(url)
            while isHeld { try await Task.sleep(for: .milliseconds(5)) }
            return try result.get()
        }
    }

    private func makeItem(_ url: String, thumbnail: Data? = nil) throws -> WishItem {
        let item = WishItem(url: URL(string: url)!, thumbnail: thumbnail)
        context.insert(item)
        try context.save()
        return item
    }

    private func wait(_ comment: Comment, until condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(5)
        while !condition() {
            try #require(ContinuousClock.now < deadline, comment)
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    // MARK: - 목록

    @Test func 넣은_순서대로_한_번씩만_담고_뺀다() {
        let (first, second) = (UUID(), UUID())
        #expect(pending.ids.isEmpty)
        pending.add(first)
        pending.add(second)
        pending.add(first)
        #expect(pending.ids == [first, second])
        #expect(defaults.stringArray(forKey: "share.pendingThumbnails") == [first.uuidString, second.uuidString])
        pending.remove(first)
        pending.remove(UUID())
        #expect(pending.ids == [second])
    }

    // MARK: - 이어받기

    @Test func 가져와서_저장하고_목록에서_뺀다() async throws {
        let items = [try makeItem("https://example.com/a"), try makeItem("https://example.com/b")]
        items.forEach { pending.add($0.id) }
        service.resume(pending, in: context)
        try await wait("처리") { pending.ids.isEmpty }
        #expect(items.allSatisfy { $0.thumbnail != nil })
        #expect(fetcher.urls == items.map(\.url))
        #expect(!context.hasChanges)
    }

    @Test(arguments: [Result<Data?, any Error>.failure(URLError(.timedOut)), .success(nil)])
    func 실패해도_목록에서_빼고_다시_가져오지_않는다(result: Result<Data?, any Error>) async throws {
        let item = try makeItem("https://example.com/a")
        fetcher.result = result
        pending.add(item.id)
        service.resume(pending, in: context)
        try await wait("처리") { pending.ids.isEmpty }
        service.resume(pending, in: context)
        try await Task.sleep(for: .milliseconds(100))
        #expect(fetcher.urls.count == 1)
        #expect(item.thumbnail == nil)
    }

    @Test func 지워졌거나_썸네일이_있으면_가져오지_않고_뺀다() async throws {
        let deleted = try makeItem("https://example.com/a")
        let filled = try makeItem("https://example.com/b", thumbnail: Data([1]))
        [deleted.id, filled.id, UUID()].forEach(pending.add)
        context.delete(deleted)
        try context.save()
        service.resume(pending, in: context)
        try await wait("처리") { pending.ids.isEmpty }
        #expect(fetcher.urls.isEmpty)
        #expect(filled.thumbnail == Data([1]))
    }

    @Test func 끝날_때까지_목록에_남고_다시_불러도_겹쳐_요청하지_않는다() async throws {
        let item = try makeItem("https://example.com/a")
        fetcher.isHeld = true
        pending.add(item.id)
        service.resume(pending, in: context)
        try await wait("요청") { fetcher.urls.count == 1 }
        service.resume(pending, in: context)
        try await Task.sleep(for: .milliseconds(50))
        #expect(pending.ids == [item.id])
        #expect(fetcher.urls.count == 1)
        fetcher.isHeld = false
        try await wait("처리") { pending.ids.isEmpty }
        #expect(item.thumbnail != nil)
    }

    @Test func 가져오는_사이_들어온_링크도_처리한다() async throws {
        let first = try makeItem("https://example.com/a")
        let second = try makeItem("https://example.com/b")
        fetcher.isHeld = true
        pending.add(first.id)
        service.resume(pending, in: context)
        try await wait("요청") { fetcher.urls.count == 1 }
        pending.add(second.id)
        fetcher.isHeld = false
        try await wait("처리") { pending.ids.isEmpty }
        #expect(second.thumbnail != nil)
    }

    @Test func 가져오는_사이_링크를_지워도_안전하다() async throws {
        let item = try makeItem("https://example.com/a")
        fetcher.isHeld = true
        pending.add(item.id)
        service.resume(pending, in: context)
        try await wait("요청") { fetcher.urls.count == 1 }
        context.delete(item)
        try context.save()
        fetcher.isHeld = false
        try await wait("처리") { pending.ids.isEmpty }
        #expect(try context.fetchCount(FetchDescriptor<WishItem>()) == 0)
    }

    @Test func 저장하지_않은_변경을_건드리지_않는다() async throws {
        let item = try makeItem("https://example.com/a")
        let edited = try makeItem("https://example.com/b", thumbnail: Data([1]))
        fetcher.isHeld = true
        pending.add(item.id)
        edited.title = "고치는 중"
        service.resume(pending, in: context)
        try await wait("요청") { fetcher.urls.count == 1 }
        fetcher.isHeld = false
        try await wait("처리") { pending.ids.isEmpty }
        #expect(edited.title == "고치는 중")
    }
}
