import Foundation
import Observation

/// 클립보드의 링크를 링크 추가 시트에 넣어 준다. (구현: #4)
@Observable
final class ClipboardLinkService {
    /// 클립보드의 최근 항목이 자동으로 넣을 http(s) 링크이면 돌려준다.
    func linkForAutofill() async -> URL? { nil }

    /// 자동으로 넣은 주소를 저장했을 때 부른다. 같은 주소를 다시 넣지 않는다.
    func markSaved(_ url: URL) {}
}
