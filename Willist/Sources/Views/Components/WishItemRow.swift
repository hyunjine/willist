import SwiftUI

/// 카테고리 상세의 링크 한 줄. (구현: #6)
/// 왼쪽 원을 탭하면 `onToggle`, 나머지를 탭하면 `onOpen` 이 불린다.
struct WishItemRow: View {
    let item: WishItem
    let onToggle: () -> Void
    let onOpen: () -> Void

    var body: some View {
        HStack {
            Button(item.isPurchased ? "✓" : "○", action: onToggle)
            Button(item.title ?? item.url.absoluteString, action: onOpen)
        }
        .buttonStyle(.plain)
    }
}
