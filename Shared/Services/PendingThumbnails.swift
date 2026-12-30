import Foundation

/// 공유 확장이 썸네일을 가져오지 못한 링크의 대기 목록. 앱이 켜지거나 앞으로 돌아올 때 한 번 더 가져온다.
struct PendingThumbnails {
    private static let key = "share.pendingThumbnails"

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// 앱과 확장이 함께 쓰는 목록. App Group 저장 공간을 열 수 없으면 nil.
    static var shared: PendingThumbnails? {
        UserDefaults(suiteName: SharedStore.appGroup).map(PendingThumbnails.init(defaults:))
    }

    /// 넣은 순서대로 돌려준다.
    var ids: [UUID] {
        (defaults.stringArray(forKey: Self.key) ?? []).compactMap(UUID.init(uuidString:))
    }

    func add(_ id: UUID) {
        guard !ids.contains(id) else { return }
        save(ids + [id])
    }

    func remove(_ id: UUID) {
        guard ids.contains(id) else { return }
        save(ids.filter { $0 != id })
    }

    private func save(_ ids: [UUID]) {
        defaults.set(ids.map(\.uuidString), forKey: Self.key)
    }
}
