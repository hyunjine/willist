import Foundation
import OSLog
import SwiftData

/// 앱이 쓸 저장소를 연다.
enum AppStore {
    /// App Group 저장소를 열고, 예전 저장소의 데이터를 옮긴다.
    /// 하나라도 실패하면 빈 목록이 보이지 않도록 저장소를 돌려주지 않는다.
    static func open() -> Result<ModelContainer, any Error> {
        Result {
            let container = try SharedStore.open()
            try LegacyStoreMigration.run(into: container)
            return container
        }.mapError { error in
            Logger(subsystem: "com.hyunjine.willist", category: "store").error("저장소를 열지 못함: \(error)")
            return error
        }
    }
}
