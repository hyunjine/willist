import SwiftData
import SwiftUI

@main
struct WillistApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var clipboard = ClipboardLinkService()
    @State private var thumbnails = ThumbnailService()
    @State private var categoryThumbnails = CategoryThumbnailService()
    @State private var store = Self.openStore()

    var body: some Scene {
        WindowGroup {
            switch store {
            case .success(let container):
                HomeView()
                    .environment(clipboard)
                    .environment(thumbnails)
                    .environment(categoryThumbnails)
                    .modelContainer(container)
                    .onChange(of: scenePhase, initial: true) {
                        if scenePhase == .active { resumeThumbnails(in: container) }
                    }
            case .failure:
                StoreFailureView { store = Self.openStore() }
            }
        }
    }

    /// 공유 확장이 가져오지 못한 링크 이미지와, 아직 없는 카테고리 썸네일을 채운다.
    private func resumeThumbnails(in container: ModelContainer) {
        // 샘플 데이터에는 없는 항목이라 실제 대기 목록과 시도 기록에서 빠져 버린다.
        guard !Self.usesSampleData else { return }
        categoryThumbnails.fillMissing(in: container.mainContext)
        guard let pending = PendingThumbnails.shared else { return }
        thumbnails.resume(pending, in: container.mainContext)
    }

    private static func openStore() -> Result<ModelContainer, any Error> {
        #if DEBUG
        if usesSampleData { return .success(SampleData.container()) }
        #endif
        return AppStore.open()
    }

    private static var usesSampleData: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "sampleData")
        #else
        false
        #endif
    }
}
