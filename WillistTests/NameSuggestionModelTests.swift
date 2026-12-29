import Foundation
import Testing
@testable import Willist

@MainActor
struct NameSuggestionModelTests {
    /// 테스트가 원하는 때에 추천을 내보낸다.
    final class FakeService: NameSuggesting {
        private(set) var prewarmCount = 0
        private(set) var requests: [(url: URL, sharedText: String?)] = []
        private(set) var cancelled: [URL] = []
        private var continuations: [AsyncStream<String>.Continuation] = []

        func prewarm() { prewarmCount += 1 }

        func suggestions(for url: URL, sharedText: String?) -> AsyncStream<String> {
            requests.append((url, sharedText))
            let (stream, continuation) = AsyncStream.makeStream(of: String.self)
            continuations.append(continuation)
            continuation.onTermination = { reason in
                guard case .cancelled = reason else { return }
                Task { @MainActor in self.cancelled.append(url) }
            }
            return stream
        }

        func send(_ name: String, to index: Int = 0) { continuations[index].yield(name) }
    }

    let service = FakeService()
    let url = URL(string: "https://musinsa.com/products/1")!
    let other = URL(string: "https://musinsa.com/products/2")!

    private func makeModel(typingDelay: Duration = .milliseconds(30)) -> NameSuggestionModel {
        NameSuggestionModel(service: service, typingDelay: typingDelay)
    }

    private func wait(until condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(5)
        while !condition() {
            try #require(ContinuousClock.now < deadline, "시간 초과")
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    /// 이미 예약된 작업이 모두 돌 시간을 준다.
    private func settle() async throws { try await Task.sleep(for: .milliseconds(100)) }

    @Test func 넣은_주소는_기다리지_않고_요청하고_나중_추천이_앞의_것을_대신한다() async throws {
        let model = makeModel(typingDelay: .seconds(60))
        model.update(url: url, sharedText: "공유한 글", isNameEmpty: true)
        #expect(service.requests.map(\.url) == [url])
        #expect(service.requests.first?.sharedText == "공유한 글")
        #expect(model.suggestion == nil)
        service.send("긴 이름")
        try await wait { model.suggestion == "긴 이름" }
        service.send("이름")
        try await wait { model.suggestion == "이름" }
    }

    @Test func 입력하는_동안에는_요청하지_않고_멈추면_마지막_주소로_한_번만_요청한다() async throws {
        let model = makeModel(typingDelay: .milliseconds(300))
        for path in ["a", "ab", "abc"] {
            model.update(url: url.appending(path: path), isNameEmpty: true, isTyping: true)
        }
        #expect(service.requests.isEmpty)
        try await wait { !service.requests.isEmpty }
        try await settle()
        #expect(service.requests.map(\.url) == [url.appending(path: "abc")])
    }

    @Test func 입력을_마치면_남은_대기_없이_요청한다() async throws {
        let model = makeModel()
        model.update(url: url, isNameEmpty: true, isTyping: true)
        #expect(service.requests.isEmpty)
        model.update(url: url, isNameEmpty: true)
        #expect(service.requests.count == 1)
        try await settle()
        #expect(service.requests.count == 1)
    }

    @Test func 주소가_바뀌면_추천이_바로_사라지고_이전_요청은_취소된다() async throws {
        let model = makeModel()
        model.update(url: url, isNameEmpty: true)
        service.send("이전")
        try await wait { model.suggestion == "이전" }
        model.update(url: other, isNameEmpty: true, isTyping: true)
        #expect(model.suggestion == nil)
        try await wait { service.cancelled == [url] }
        try await wait { service.requests.count == 2 }
        service.send("새것", to: 1)
        try await wait { model.suggestion == "새것" }
    }

    @Test func 이미_내보낸_이전_주소의_추천도_보이지_않는다() async throws {
        let model = makeModel()
        model.update(url: url, isNameEmpty: true)
        await Task.yield()
        service.send("이전")
        model.update(url: other, isNameEmpty: true)
        try await settle()
        #expect(model.suggestion == nil)
    }

    @Test func 주소가_형식에_맞지_않으면_지우고_요청하지_않는다() async throws {
        let model = makeModel()
        model.update(url: url, isNameEmpty: true)
        service.send("이름")
        try await wait { model.suggestion != nil }
        model.update(url: nil, isNameEmpty: true)
        #expect(model.suggestion == nil)
        #expect(service.requests.count == 1)
    }

    @Test func 이름을_입력하면_사라지고_비우면_다시_요청하지_않고_보인다() async throws {
        let model = makeModel()
        model.update(url: url, isNameEmpty: true)
        service.send("긴 이름")
        try await wait { model.suggestion != nil }
        model.update(url: url, isNameEmpty: false)
        #expect(model.suggestion == nil)
        service.send("이름")
        try await settle()
        #expect(model.suggestion == nil)
        model.update(url: url, isNameEmpty: true)
        #expect(model.suggestion == "이름")
        #expect(service.requests.count == 1)
    }

    @Test func 이름이_있으면_요청하지_않고_비우면_그때_요청한다() async throws {
        let model = makeModel()
        model.update(url: url, isNameEmpty: false)
        model.update(url: other, isNameEmpty: false, isTyping: true)
        try await settle()
        #expect(service.requests.isEmpty)
        model.update(url: other, isNameEmpty: true)
        #expect(service.requests.map(\.url) == [other])
    }

    @Test func 기다리는_중에_이름을_입력하면_요청하지_않는다() async throws {
        let model = makeModel()
        model.update(url: url, isNameEmpty: true, isTyping: true)
        model.update(url: url, isNameEmpty: false, isTyping: true)
        try await settle()
        #expect(service.requests.isEmpty)
    }

    @Test func 닫으면_대기와_요청을_모두_멈춘다() async throws {
        let model = makeModel()
        model.update(url: url, isNameEmpty: true)
        model.cancel()
        try await wait { service.cancelled == [url] }
        model.update(url: other, isNameEmpty: true, isTyping: true)
        model.cancel()
        try await settle()
        #expect(service.requests.count == 1)
        #expect(model.suggestion == nil)
    }

    @Test func 화면이_사라져_해제되면_요청도_멈춘다() async throws {
        var model: NameSuggestionModel? = makeModel()
        model?.update(url: url, isNameEmpty: true)
        await Task.yield()
        model = nil
        try await wait { service.cancelled == [url] }
    }
}
