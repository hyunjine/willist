import SwiftUI

/// 내비게이션 바 가운데 제목을 Liquid Glass 캡슐로 감싼 라벨 (HDS `ToolBar / Title`).
/// 직접 쓰기보다 `glassNavigationTitle(_:)` 수정자로 붙인다.
struct GlassNavigationTitle: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 17, weight: .medium))
            .lineLimit(1)
            .frame(maxWidth: 200)
            .fixedSize()
            .padding(.horizontal, 16)
            .frame(height: 44)
            .glassEffect(.regular, in: .capsule)
            .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// 인라인 내비게이션 제목을 Liquid Glass 캡슐 안에 보여 준다.
    func glassNavigationTitle(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    GlassNavigationTitle(title: title)
                }
                .sharedBackgroundVisibility(.hidden)
            }
    }
}
