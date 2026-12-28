import SwiftUI

/// 카테고리 추가 · 이름 수정 시트. (구현: #8)
struct CategoryEditSheet: View {
    enum Mode {
        case add
        case rename(WishCategory)
    }

    let mode: Mode

    var body: some View { Text("카테고리") }
}
