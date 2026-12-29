import Foundation
import SwiftData
import Testing
import UIKit
@testable import Willist

@MainActor
final class ShareSaveModelTests {
    private struct Failure: Error {}

    private let suite = UUID().uuidString
    private let defaults: UserDefaults
    private let store: TestStore
    private let container: ModelContainer
    private let names = NameSuggestionModelTests.FakeService()
    private let link = URL(string: "https://nike.com/kr/t/air-force-1-07")!
    private let image = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 300)).pngData { $0.fill(CGRect(x: 0, y: 0, width: 400, height: 300)) }

    init() throws {
        defaults = try #require(UserDefaults(suiteName: suite))
        store = try TestStore()
        container = try store.open()
    }

    deinit { UserDefaults.standard.removePersistentDomain(forName: suite) }

    private var pending: [UUID] { PendingThumbnails(defaults: defaults).ids }

    private func addCategories(_ names: String...) throws -> [UUID] {
        let context = ModelContext(container)
        let categories = names.enumerated().map {
            WishCategory(name: $1, createdAt: Date(timeIntervalSince1970: Double($0)))
        }
        // 넣은 순서가 아니라 만든 시각 순서로 읽는지 보려고 거꾸로 넣는다.
        categories.reversed().forEach(context.insert)
        try context.save()
        return categories.map(\.id)
    }

    private func makeModel(
        receives link: Bool = true,
        openStore: (() throws -> ModelContainer)? = nil,
        fetchImage: @escaping ThumbnailService.ImageFetcher = { _ in nil }
    ) -> ShareSaveModel {
        let model = ShareSaveModel(
            openStore: openStore ?? { [container] in container },
            defaults: defaults,
            suggester: NameSuggestionModel(service: names),
            fetchImage: fetchImage
        )
        if link { model.receive(SharedContent(urls: [self.link], texts: ["에어포스 1 '07"])) }
        return model
    }

    /// 저장된 링크를 새로 읽는다.
    private func savedItems() throws -> [WishItem] {
        try ModelContext(store.open()).fetch(FetchDescriptor<WishItem>())
    }

    private func savedCategoryNames() throws -> [String] {
        try ModelContext(store.open()).fetch(FetchDescriptor<WishCategory>(sortBy: [SortDescriptor(\.createdAt)])).map(\.name)
    }

    // MARK: 카테고리

    @Test func 저장한_적이_없으면_목록의_첫_번째를_고른다() throws {
        let ids = try addCategories("옷", "책")
        let model = makeModel()
        #expect(model.categories.map(\.name) == ["옷", "책"])
        #expect(model.selection == .category(ids[0]))
    }

    @Test func 마지막에_저장한_카테고리를_미리_고른다() throws {
        let ids = try addCategories("옷", "책")
        let model = makeModel()
        model.selection = .category(ids[1])
        #expect(model.save())
        #expect(makeModel().selection == .category(ids[1]))
    }

    @Test func 마지막_카테고리가_지워졌으면_첫_번째를_고른다() throws {
        let ids = try addCategories("옷", "책")
        defaults.set(UUID().uuidString, forKey: ShareSaveModel.lastCategoryKey)
        #expect(makeModel().selection == .category(ids[0]))
    }

    @Test func 고르기만_하고_닫으면_기억하지_않는다() throws {
        let ids = try addCategories("옷", "책")
        makeModel().selection = .category(ids[1])
        #expect(makeModel().selection == .category(ids[0]))
    }

    @Test func 카테고리가_없으면_새_카테고리로_시작하고_함께_만든다() throws {
        let model = makeModel()
        #expect(model.selection == .new)
        #expect(!model.canSave)
        model.categoryName = "   "
        #expect(!model.canSave && !model.save())
        model.categoryName = String(repeating: "가", count: 21)
        #expect(!model.canSave)
        model.categoryName = " 신발 "
        #expect(model.canSave && model.save())

        let item = try #require(try savedItems().first)
        #expect(item.category?.name == "신발")
        #expect(try savedCategoryNames() == ["신발"])
        #expect(makeModel().selection == .category(try #require(item.category?.id)))
    }

    @Test func 창이_떠_있는_동안_카테고리가_지워지면_저장하지_않고_다시_고르게_한다() throws {
        let ids = try addCategories("옷", "책")
        let model = makeModel()
        model.titleText = "신발"
        let app = try ModelContext(store.open())
        try app.delete(model: WishCategory.self, where: #Predicate { $0.name == "옷" })
        try app.save()

        #expect(!model.save())
        #expect(model.isSaveFailed && model.titleText == "신발")
        #expect(model.selection == .category(ids[1]))
        #expect(try savedItems().isEmpty)
        #expect(model.save())
        #expect(try savedItems().first?.category?.id == ids[1])
    }

    // MARK: 링크와 이름

    @Test func 링크와_이름을_저장한다() throws {
        _ = try addCategories("옷")
        let model = makeModel()
        model.titleText = " 에어포스 "
        #expect(model.save())
        let item = try #require(try savedItems().first)
        #expect(item.url == link && item.title == "에어포스" && item.category?.name == "옷")
    }

    @Test func 이름이_비면_없는_채로_저장한다() throws {
        _ = try addCategories("옷")
        let model = makeModel()
        model.titleText = "  "
        #expect(model.save())
        #expect(try savedItems().first?.title == nil)
    }

    @Test func 링크를_읽기_전이거나_없으면_저장할_수_없다() throws {
        _ = try addCategories("옷")
        let model = makeModel(receives: false)
        #expect(model.link == .loading && !model.canSave && !model.save())
        model.receive(SharedContent(urls: [], texts: ["링크 없는 글"]))
        #expect(model.link == .missing && !model.canSave && !model.save())
        #expect(try savedItems().isEmpty)
        #expect(names.requests.isEmpty)
    }

    @Test func 여러_번_눌러도_한_번만_저장한다() throws {
        _ = try addCategories("옷")
        let model = makeModel()
        #expect(model.save())
        #expect(!model.canSave && !model.save() && !model.save())
        #expect(try savedItems().count == 1)
    }

    @Test func 추천은_이름이_비었을_때만_보이고_탭해야_들어간다() async throws {
        let model = makeModel()
        #expect(names.requests.map(\.url) == [link])
        #expect(names.requests.first?.sharedText == "에어포스 1 '07")
        names.send("에어포스 1 '07")
        try await wait { model.suggestion != nil }
        #expect(model.titleText.isEmpty)
        model.titleText = "운동화"
        #expect(model.suggestion == nil)
        model.applySuggestion()
        #expect(model.titleText == "운동화")
        model.titleText = ""
        model.applySuggestion()
        #expect(model.titleText == "에어포스 1 '07" && model.suggestion == nil)
        #expect(names.requests.count == 1)
    }

    // MARK: 저장 실패

    @Test func 저장에_실패하면_알리고_입력을_지킨다() throws {
        let ids = try addCategories("옷")
        let model = makeModel()
        model.selection = .new
        model.categoryName = "신발"
        model.titleText = "에어포스"
        try store.rejectWrites()
        #expect(!model.save())
        #expect(model.isSaveFailed && !model.isSaved && model.canSave)
        #expect(model.selection == .new && model.categoryName == "신발" && model.titleText == "에어포스")
        #expect(pending.isEmpty)
        #expect(defaults.string(forKey: ShareSaveModel.lastCategoryKey) == nil)

        try store.acceptWrites()
        #expect(model.save())
        #expect(try savedCategoryNames().sorted() == ["신발", "옷"])
        #expect(try savedItems().map(\.category?.name) == ["신발"])
        #expect(ids.count == 1)
    }

    @Test func 저장소를_못_열면_알리고_다시_열리면_카테고리부터_보여준다() throws {
        let ids = try addCategories("옷")
        var isBroken = true
        let model = makeModel(openStore: { [container] in
            if isBroken { throw Failure() }
            return container
        })
        #expect(model.isSaveFailed && model.selection == nil)
        model.titleText = "에어포스"
        model.isSaveFailed = false
        #expect(!model.save())
        #expect(model.isSaveFailed)

        isBroken = false
        model.isSaveFailed = false
        #expect(!model.save())
        #expect(!model.isSaveFailed && model.selection == .category(ids[0]) && model.titleText == "에어포스")
        #expect(try savedItems().isEmpty)
        #expect(model.save())
        #expect(try savedItems().count == 1)
    }

    // MARK: 썸네일

    @Test func 이미_가져온_썸네일은_함께_저장한다() async throws {
        _ = try addCategories("옷")
        let model = makeModel(fetchImage: { [image] _ in image })
        await model.loadThumbnail()
        #expect(model.thumbnailData != nil)
        #expect(model.save())
        #expect(try savedItems().first?.thumbnail == model.thumbnailData)
        #expect(pending.isEmpty)
    }

    @Test func 가져오는_중이면_기다리지_않고_앱에_넘긴다() async throws {
        _ = try addCategories("옷")
        let model = makeModel(fetchImage: { _ in
            try await Task.sleep(for: .seconds(60))
            return nil
        })
        let task = Task { await model.loadThumbnail() }
        await Task.yield()
        #expect(model.save())
        task.cancel()
        let item = try #require(try savedItems().first)
        #expect(item.thumbnail == nil && pending == [item.id])
    }

    @Test func 가져오지_못했으면_앱에_넘긴다() async throws {
        _ = try addCategories("옷")
        let model = makeModel(fetchImage: { _ in throw Failure() })
        await model.loadThumbnail()
        #expect(model.save())
        #expect(pending == (try savedItems().map(\.id)))
    }

    @Test func 대표_이미지가_없으면_넘기지_않는다() async throws {
        _ = try addCategories("옷")
        let model = makeModel(fetchImage: { _ in nil })
        await model.loadThumbnail()
        #expect(model.save())
        #expect(try savedItems().first?.thumbnail == nil)
        #expect(pending.isEmpty)
    }

    private func wait(until condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(5)
        while !condition() {
            try #require(ContinuousClock.now < deadline, "시간 초과")
            try await Task.sleep(for: .milliseconds(5))
        }
    }
}
