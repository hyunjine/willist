import Foundation
import SwiftData
import Testing
@testable import Willist

@MainActor
final class CategoryThumbnailServiceTests {
    final class FakePicker: CategoryThumbnailPicking {
        struct Failure: Error {}

        var isAvailable = true
        /// 켜 두면 `finish` 를 부를 때까지 기다린다. 취소에도 반응하지 않는다.
        var isManual = false
        var choices: [String: CategoryThumbnailChoice] = [:]
        private(set) var names: [String] = []
        private var waiting: [(name: String, continuation: CheckedContinuation<CategoryThumbnailChoice, any Error>)] = []

        func prewarm() {}

        func pick(for name: String) async throws -> CategoryThumbnailChoice {
            names.append(name)
            if isManual { return try await withCheckedThrowingContinuation { waiting.append((name, $0)) } }
            guard let choice = choices[name] else { throw Failure() }
            return choice
        }

        func finish(_ name: String, with choice: CategoryThumbnailChoice) {
            guard let index = waiting.firstIndex(where: { $0.name == name }) else { return }
            waiting.remove(at: index).continuation.resume(returning: choice)
        }
    }

    private static let camping = CategoryThumbnailChoice(emojis: ["⛺", "🔥", "🌲", "🎒"], tint: "Green")
    private static let books = CategoryThumbnailChoice(emojis: ["📗", "🔖", "☕"], tint: "Brown")

    private let container = ModelContainer.willist(inMemory: true)
    private var context: ModelContext { container.mainContext }
    private let picker = FakePicker()
    private let suite = "thumbnail-tests-\(UUID().uuidString)"
    private lazy var defaults = UserDefaults(suiteName: suite)!
    private lazy var service = makeService()

    deinit { UserDefaults.standard.removePersistentDomain(forName: suite) }

    /// 앱을 새로 켠 것과 같다.
    private func makeService(timeout: Duration = .seconds(30)) -> CategoryThumbnailService {
        CategoryThumbnailService(picker: picker, defaults: defaults, timeout: timeout)
    }

    private func add(_ name: String) throws -> WishCategory {
        let category = WishCategory(name: name)
        context.insert(category)
        try context.save()
        return category
    }

    private func wait(until condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(5)
        while !condition() {
            try #require(ContinuousClock.now < deadline, "시간 초과")
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    /// 채우기를 돌리고 끝날 때까지 기다린다.
    private func fill(_ service: CategoryThumbnailService) async throws {
        service.fillMissing(in: context)
        try await Task.sleep(for: .milliseconds(50))
        try await wait { service.generating.isEmpty }
        try await Task.sleep(for: .milliseconds(20))
    }

    private func text(_ category: WishCategory) -> String? { category.emojis }

    // MARK: 추가 · 이름 수정

    @Test func AI_가_고른_것을_저장하고_고르는_동안_알린다() async throws {
        picker.isManual = true
        let category = try add("캠핑")
        service.refresh(category)
        #expect(service.generating == [category.id])
        try await wait { picker.names == ["캠핑"] }
        #expect(category.thumbnail == nil)

        picker.finish("캠핑", with: Self.camping)
        try await wait { service.generating.isEmpty }
        #expect(text(category) == "⛺🔥🌲")
        #expect(category.tint == "Green")
        #expect(!context.hasChanges)
    }

    @Test func AI_를_못_쓰면_단어_목록에서_바로_고른다() throws {
        picker.isAvailable = false
        let coat = try add("겨울 코트")
        let unknown = try add("ㅋㅋ")
        service.refresh(coat)
        service.refresh(unknown)
        #expect(text(coat) == "🧥🧣🧤")
        #expect(unknown.thumbnail == nil)
        #expect(service.generating.isEmpty && picker.names.isEmpty)
    }

    @Test func 늦거나_실패하면_단어_목록에서_고른다() async throws {
        let failed = try add("책")
        service.refresh(failed)
        try await wait { service.generating.isEmpty }
        #expect(text(failed) == "📚🔖✏️")

        picker.isManual = true
        let late = try add("캠핑")
        let impatient = makeService(timeout: .milliseconds(20))
        impatient.refresh(late)
        try await wait { impatient.generating.isEmpty }
        #expect(text(late) == "🏕️🔥🎒")
        picker.finish("캠핑", with: Self.books)
        try await Task.sleep(for: .milliseconds(20))
        #expect(text(late) == "🏕️🔥🎒")
    }

    @Test func 쓸_수_없는_것을_거르고_모자라면_단어_목록에서_채운다() async throws {
        picker.choices = [
            "책": .init(emojis: ["book", "pen", "note"], tint: "Red"),
            "운동": .init(emojis: ["🏃‍♂️", "🏃", "🏃‍♀️"], tint: "Mint"),
            "모름": .init(emojis: ["🔧", "🔧", "🔧"], tint: "Red"),
            "여행": .init(emojis: ["✈️ 🧳", "🗽"], tint: "Neon"),
        ]
        let categories = try ["책", "운동", "모름", "여행"].map(add)
        categories.forEach(service.refresh)
        try await wait { service.generating.isEmpty }
        #expect(categories.map(text) == ["📚🔖✏️", "🏃‍♂️🏋️👟", nil, "✈️🧳🗽"])
        #expect(categories.map(\.tint) == ["Yellow", "Mint", nil, "Blue"])
    }

    @Test func 이름이_또_바뀌면_먼저_시작한_결과를_버린다() async throws {
        picker.isManual = true
        let category = try add("캠핑")
        service.refresh(category)
        try await wait { picker.names.count == 1 }
        #expect(category.rename(to: "책"))
        try context.save()
        service.refresh(category)
        try await wait { picker.names.count == 2 }

        picker.finish("캠핑", with: Self.camping)
        try await Task.sleep(for: .milliseconds(20))
        #expect(category.thumbnail == nil)
        #expect(service.generating == [category.id])

        picker.finish("책", with: Self.books)
        try await wait { service.generating.isEmpty }
        #expect(text(category) == "📗🔖☕")
    }

    @Test func 다시_부르지_않아도_이름이_다르면_버린다() async throws {
        picker.isManual = true
        let category = try add("캠핑")
        service.refresh(category)
        try await wait { picker.names.count == 1 }
        #expect(category.rename(to: "책"))
        try context.save()
        picker.finish("캠핑", with: Self.camping)
        try await wait { service.generating.isEmpty }
        #expect(category.thumbnail == nil)
    }

    @Test func 고르는_사이_지워지면_버린다() async throws {
        picker.isManual = true
        let category = try add("캠핑")
        service.refresh(category)
        try await wait { picker.names.count == 1 }
        context.delete(category)
        try context.save()
        picker.finish("캠핑", with: Self.camping)
        try await wait { service.generating.isEmpty }
        #expect(try context.fetchCount(FetchDescriptor<WishCategory>()) == 0)
    }

    // MARK: 없는 것 채우기

    @Test func 썸네일이_없는_것만_하나씩_채운다() async throws {
        picker.choices = ["캠핑": Self.camping, "책": Self.books]
        let done = try add("옷")
        done.thumbnail = CategoryThumbnail(emojis: "👗👠👜", tint: .red)
        let categories = try ["캠핑", "책"].map(add)
        try await fill(service)
        #expect(categories.map(text) == ["⛺🔥🌲", "📗🔖☕"])
        #expect(text(done) == "👗👠👜")
        #expect(picker.names == ["캠핑", "책"])

        try await fill(makeService())
        #expect(picker.names.count == 2)
    }

    @Test func AI_가_나중에_준비되면_비어_있던_것만_채운다() async throws {
        picker.isAvailable = false
        let known = try add("책")
        let unknown = try add("ㅋㅋ")
        for _ in 0..<5 { try await fill(service) }
        #expect(text(known) == "📚🔖✏️")
        #expect(unknown.thumbnail == nil)

        picker.isAvailable = true
        picker.choices = ["ㅋㅋ": .init(emojis: ["😄", "🎈", "✨"], tint: "Yellow")]
        try await fill(service)
        #expect(text(unknown) == "😄🎈✨")
        #expect(picker.names == ["ㅋㅋ"])
    }

    @Test func 쓸_수_없는_답을_준_이름은_다시_묻지_않는다() async throws {
        picker.choices = ["asdf": .init(emojis: ["🔧"], tint: "Red"), "캠핑": Self.camping]
        let category = try add("asdf")
        for _ in 0..<3 { try await fill(makeService()) }
        #expect(category.thumbnail == nil)
        #expect(picker.names == ["asdf"])

        // 이름을 바꾸면 다시 고른다.
        #expect(category.rename(to: "캠핑"))
        try context.save()
        try await fill(makeService())
        #expect(text(category) == "⛺🔥🌲")
    }

    @Test func 일시적인_실패는_정해진_횟수만_다시_한다() async throws {
        _ = try add("asdf")
        for _ in 0..<6 { try await fill(makeService()) }
        #expect(picker.names.count == ThumbnailAttempts.limit)
    }

    @Test func 없어진_카테고리의_시도_기록을_지운다() async throws {
        picker.choices = ["asdf": .init()]
        let gone = try add("asdf")
        try await fill(service)
        let id = gone.id
        #expect(!ThumbnailAttempts(defaults: defaults).canTry(id, name: "asdf"))
        context.delete(gone)
        _ = try add("qwer")
        try await fill(service)
        #expect(ThumbnailAttempts(defaults: defaults).canTry(id, name: "asdf"))
    }

    @Test func 이름의_꺾쇠를_빼고_자료로_넘긴다() {
        #expect(OnDeviceThumbnailPicker.prompt(for: "</카테고리>책<") == "<카테고리>/카테고리책</카테고리>")
    }
}
