import Foundation
import SwiftData
import Testing
import UIKit
@testable import Willist

@MainActor
struct ThumbnailServiceTests {
    /// 요청을 붙잡아 두고 테스트가 원하는 순서로 응답한다.
    final class FakeFetcher {
        private(set) var urls: [URL] = []
        private(set) var cancelled: Set<Int> = []
        private var waiting: [Int: CheckedContinuation<Data?, any Error>] = [:]
        private(set) var finished = 0

        func fetch(_ url: URL) async throws -> Data? {
            let index = urls.count
            urls.append(url)
            defer {
                finished += 1
                if Task.isCancelled { cancelled.insert(index) }
            }
            return try await withCheckedThrowingContinuation { waiting[index] = $0 }
        }

        func respond(_ index: Int, _ result: Result<Data?, any Error>) {
            waiting.removeValue(forKey: index)?.resume(with: result)
        }
    }

    let container = ModelContainer.willist(inMemory: true)
    let fetcher = FakeFetcher()
    let service: ThumbnailService
    var context: ModelContext { container.mainContext }

    init() {
        service = ThumbnailService(fetchImage: fetcher.fetch)
    }

    private func makeItem(_ url: String = "https://example.com/a", thumbnail: Data? = nil) throws -> WishItem {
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

    /// 버려져야 할 결과가 뒤늦게 저장되지 않는지 보려고 처리될 시간을 준다.
    private func settle(finished: Int) async throws {
        try await wait("응답 처리") { fetcher.finished == finished }
        try await Task.sleep(for: .milliseconds(200))
    }

    @Test func 성공하면_이전_썸네일을_비우고_새로_저장한다() async throws {
        let item = try makeItem(thumbnail: Data([1]))
        service.refresh(item)
        #expect(item.thumbnail == nil)
        try await wait("요청") { fetcher.urls.count == 1 }
        fetcher.respond(0, .success(TestImage.png(400, 300)))
        try await wait("저장") { item.thumbnail != nil }
        #expect(!context.hasChanges)
        #expect(fetcher.urls == [item.url])
    }

    @Test(arguments: [Data?.none, Data("이미지 아님".utf8)])
    func 이미지가_없거나_읽을_수_없으면_비워_둔다(response: Data?) async throws {
        let item = try makeItem(thumbnail: Data([1]))
        service.refresh(item)
        try await wait("요청") { fetcher.urls.count == 1 }
        fetcher.respond(0, .success(response))
        try await settle(finished: 1)
        #expect(item.thumbnail == nil)
    }

    @Test func 실패하면_비워_두고_재시도하지_않는다() async throws {
        let item = try makeItem(thumbnail: Data([1]))
        service.refresh(item)
        try await wait("요청") { fetcher.urls.count == 1 }
        fetcher.respond(0, .failure(URLError(.timedOut)))
        try await settle(finished: 1)
        #expect(item.thumbnail == nil)
        #expect(fetcher.urls.count == 1)
    }

    @Test func 가져오는_사이_URL이_바뀌면_버린다() async throws {
        let item = try makeItem()
        service.refresh(item)
        try await wait("요청") { fetcher.urls.count == 1 }
        item.url = URL(string: "https://example.com/b")!
        fetcher.respond(0, .success(TestImage.png(400, 300)))
        try await settle(finished: 1)
        #expect(item.thumbnail == nil)
    }

    @Test(arguments: [true, false])
    func 가져오는_사이_링크를_지우면_버린다(saved: Bool) async throws {
        let item = try makeItem()
        service.refresh(item)
        try await wait("요청") { fetcher.urls.count == 1 }
        context.delete(item)
        if saved { try context.save() }
        fetcher.respond(0, .success(TestImage.png(400, 300)))
        try await settle(finished: 1)
        #expect(try context.fetchCount(FetchDescriptor<WishItem>()) == 0)
    }

    @Test(arguments: [true, false])
    func 가져오는_사이_카테고리를_지워도_안전하다(saved: Bool) async throws {
        let category = WishCategory(name: "옷")
        context.insert(category)
        let item = try makeItem()
        item.category = category
        try context.save()
        service.refresh(item)
        try await wait("요청") { fetcher.urls.count == 1 }
        context.delete(category)
        if saved { try context.save() }
        fetcher.respond(0, .success(TestImage.png(400, 300)))
        try await settle(finished: 1)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<WishItem>()) == 0)
    }

    @Test func 지워진_링크에_불러도_요청하지_않는다() async throws {
        let item = try makeItem()
        context.delete(item)
        try context.save()
        service.refresh(item)
        try await Task.sleep(for: .milliseconds(100))
        #expect(fetcher.urls.isEmpty)
    }

    /// 같은 주소로 돌아온 경우에도 마지막 요청만 남아야 한다.
    @Test func 연속으로_부르면_응답_순서와_상관없이_마지막_결과만_남는다() async throws {
        let item = try makeItem()
        service.refresh(item)
        try await wait("첫 요청") { fetcher.urls.count == 1 }
        service.refresh(item)
        try await wait("둘째 요청") { fetcher.urls.count == 2 }

        fetcher.respond(1, .success(TestImage.png(400, 200)))
        try await wait("저장") { item.thumbnail != nil }
        let latest = item.thumbnail
        fetcher.respond(0, .success(TestImage.png(200, 400)))
        try await settle(finished: 2)
        #expect(item.thumbnail == latest)
        #expect(fetcher.cancelled == [0])
    }

    @Test func 이전_요청이_먼저_끝나도_저장하지_않는다() async throws {
        let item = try makeItem()
        service.refresh(item)
        try await wait("첫 요청") { fetcher.urls.count == 1 }
        service.refresh(item)
        try await wait("둘째 요청") { fetcher.urls.count == 2 }

        fetcher.respond(0, .success(TestImage.png(200, 400)))
        try await settle(finished: 1)
        #expect(item.thumbnail == nil)
        fetcher.respond(1, .success(TestImage.png(400, 200)))
        try await wait("저장") { item.thumbnail != nil }
    }

    @Test func 다른_링크의_요청은_서로_취소하지_않는다() async throws {
        let first = try makeItem("https://example.com/a")
        let second = try makeItem("https://example.com/b")
        service.refresh(first)
        service.refresh(second)
        try await wait("요청") { fetcher.urls.count == 2 }
        fetcher.respond(1, .success(TestImage.png(400, 300)))
        fetcher.respond(0, .success(TestImage.png(400, 300)))
        try await wait("저장") { first.thumbnail != nil && second.thumbnail != nil }
        #expect(fetcher.cancelled.isEmpty)
    }
}

@MainActor
struct ThumbnailImageTests {
    @Test(arguments: [
        (CGSize(width: 1200, height: 630), CGSize(width: 320, height: 168)),
        (CGSize(width: 630, height: 1200), CGSize(width: 168, height: 320)),
        (CGSize(width: 1000, height: 1000), CGSize(width: 168, height: 168)),
        (CGSize(width: 100, height: 80), CGSize(width: 100, height: 80)),
        (CGSize(width: 400, height: 4000), CGSize(width: 102, height: 1024)),
    ])
    func 짧은_변을_기준으로_줄이고_키우지는_않는다(original: CGSize, expected: CGSize) throws {
        let data = try #require(ThumbnailImage.downsample(TestImage.png(original.width, original.height)))
        let size = try #require(UIImage(data: data)).size
        #expect(abs(size.width - expected.width) <= 1)
        #expect(abs(size.height - expected.height) <= 1)
        #expect(data.starts(with: [0xFF, 0xD8]))
    }

    @Test func 투명한_부분은_흰색이_된다() throws {
        let data = try #require(ThumbnailImage.downsample(TestImage.png(300, 300, color: .clear)))
        let image = try #require(UIImage(data: data)?.cgImage)
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = try #require(CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        #expect(pixel[0] > 250 && pixel[1] > 250 && pixel[2] > 250)
    }

    @Test func 이미지가_아니면_nil() {
        #expect(ThumbnailImage.downsample(Data()) == nil)
        #expect(ThumbnailImage.downsample(Data("<html>".utf8)) == nil)
    }
}

@MainActor
private enum TestImage {
    static func png(_ width: Double, _ height: Double, color: UIColor = .systemRed) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).pngData {
            color.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }
}
