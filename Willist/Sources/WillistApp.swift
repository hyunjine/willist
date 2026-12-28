import SwiftData
import SwiftUI

@main
struct WillistApp: App {
    @State private var clipboard = ClipboardLinkService()
    @State private var thumbnails = ThumbnailService()
    private let container = Self.makeContainer()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(clipboard)
                .environment(thumbnails)
        }
        .modelContainer(container)
    }

    private static func makeContainer() -> ModelContainer {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "sampleData") { return SampleData.container() }
        #endif
        return .willist()
    }
}
