import Foundation
import SwiftData

/// 앱과 공유 확장이 함께 쓰는 App Group 저장소.
enum SharedStore {
    static let appGroup = "group.com.hyunjine.willist"

    enum Failure: Error {
        /// App Group 컨테이너를 열 수 없다. 서명에 App Group 이 빠졌을 때 생긴다.
        case appGroupUnavailable
    }

    /// 저장소를 연다. 없으면 만든다.
    /// 확장은 이것을 쓰고, 앱은 예전 데이터를 옮기는 `AppStore.open()` 을 쓴다.
    ///
    /// App Group 이 없을 때 다른 위치에 저장하면 나중에 데이터가 둘로 갈라지므로 실패로 처리한다.
    static func open() throws -> ModelContainer {
        try open(in: FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup))
    }

    static func open(in group: URL?) throws -> ModelContainer {
        guard let group else { throw Failure.appGroupUnavailable }
        return try .willist(at: group.appending(path: "Library/Application Support/willist.store"))
    }
}
