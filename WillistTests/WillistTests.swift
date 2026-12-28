import Foundation
import Testing
@testable import Willist

struct WillistTests {
    @Test func 앱_버전이_비어_있지_않다() {
        #expect(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String == "1.0.0")
    }
}
