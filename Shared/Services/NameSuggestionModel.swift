import Foundation
import Observation

/// 추천 이름을 단계적으로 내보내는 것. 테스트에서 바꿔 끼운다.
protocol NameSuggesting {
    func prewarm()
    func suggestions(for url: URL, sharedText: String?) -> AsyncStream<String>
}

extension NameSuggestionService: NameSuggesting {}

/// 이름 칸 아래에 보여줄 추천의 상태. 링크 시트와 공유 확장이 함께 쓴다.
///
/// 주소나 이름이 바뀔 때마다 `update` 를 부르고 `suggestion` 이 있으면 `NameSuggestionRow` 를 보여준다.
/// 화면이 닫히면 `cancel` 을 부른다. 이름 칸은 건드리지 않는다.
@Observable
final class NameSuggestionModel {
    /// 지금 보여줄 추천. 이름이 있으면 nil.
    var suggestion: String? { isNameEmpty ? latest : nil }

    private var latest: String?
    private var isNameEmpty = true

    @ObservationIgnored private let service: any NameSuggesting
    @ObservationIgnored private let typingDelay: Duration
    @ObservationIgnored private var url: URL?
    /// 이 주소로 이미 요청했는지. 이름을 썼다 지워도 다시 요청하지 않는다.
    @ObservationIgnored private var isRequested = false
    @ObservationIgnored private var delay: Task<Void, Never>?
    @ObservationIgnored private var request: Task<Void, Never>?

    init(service: any NameSuggesting = NameSuggestionService(), typingDelay: Duration = .milliseconds(500)) {
        self.service = service
        self.typingDelay = typingDelay
    }

    isolated deinit { cancel() }

    /// 화면이 열릴 때 부르면 AI 추천이 빨라진다.
    func prewarm() { service.prewarm() }

    /// 입력값을 알린다. 같은 값으로 여러 번 불러도 요청은 한 번만 한다.
    /// - Parameters:
    ///   - url: 형식에 맞는 주소. 아니면 nil.
    ///   - sharedText: 링크와 함께 공유된 글자
    ///   - isTyping: 주소를 한 글자씩 입력하는 중이면 true. 입력이 멈출 때까지 기다린다.
    func update(url: URL?, sharedText: String? = nil, isNameEmpty: Bool, isTyping: Bool = false) {
        if url != self.url {
            cancel()
            self.url = url
        }
        if isNameEmpty != self.isNameEmpty { self.isNameEmpty = isNameEmpty }

        guard isNameEmpty else {
            // 아직 요청하지 않았으면 하지 않는다. 이미 했으면 이름을 다시 비울 때를 위해 계속 받는다.
            stopDelay()
            return
        }
        guard let url, !isRequested else { return }
        guard isTyping else { return start(url, sharedText) }
        guard delay == nil else { return }
        delay = Task { [weak self, typingDelay] in
            try? await Task.sleep(for: typingDelay)
            guard !Task.isCancelled else { return }
            self?.start(url, sharedText)
        }
    }

    /// 추천을 지우고 하던 일을 멈춘다.
    func cancel() {
        stopDelay()
        request?.cancel()
        request = nil
        isRequested = false
        url = nil
        latest = nil
    }

    private func start(_ url: URL, _ sharedText: String?) {
        stopDelay()
        isRequested = true
        let names = service.suggestions(for: url, sharedText: sharedText)
        request = Task { [weak self] in
            for await name in names {
                // 취소해도 이미 내보낸 값이 올 수 있다.
                guard !Task.isCancelled else { return }
                self?.latest = name
            }
        }
    }

    private func stopDelay() {
        delay?.cancel()
        delay = nil
    }
}
