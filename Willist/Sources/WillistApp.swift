import SwiftData
import SwiftUI

@main
struct WillistApp: App {
    @State private var clipboard = ClipboardLinkService()
    @State private var thumbnails = ThumbnailService()
    @State private var store = Self.openStore()

    var body: some Scene {
        WindowGroup {
            switch store {
            case .success(let container):
                HomeView()
                    .environment(clipboard)
                    .environment(thumbnails)
                    .modelContainer(container)
            case .failure:
                StoreFailureView { store = Self.openStore() }
            }
        }
    }

    private static func openStore() -> Result<ModelContainer, any Error> {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "sampleData") { return .success(SampleData.container()) }
        #endif
        return AppStore.open()
    }
}
