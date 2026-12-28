import SwiftUI

/// 링크 추가 · 수정 시트. (구현: #11)
struct LinkEditSheet: View {
    enum Mode {
        case add(WishCategory)
        case edit(WishItem)
    }

    let mode: Mode

    var body: some View { Text("링크") }
}
