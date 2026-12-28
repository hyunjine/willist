import Foundation
import Observation

/// 링크 페이지의 대표 이미지를 가져와 링크에 저장한다. (구현: #5)
@Observable
final class ThumbnailService {
    /// 기존 썸네일을 비우고 한 번 가져온다. 바로 돌아오고, 작업은 화면이 닫혀도 이어진다.
    /// 새로 저장한 링크와 URL 을 고친 링크에 부른다.
    func refresh(_ item: WishItem) {}
}
