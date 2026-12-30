import SwiftUI

/// 빈 상태 안내 (HDS `Content Unavailable`).
/// 심볼 48pt · 제목 Title2 Bold · 설명 Subheadline · Glass Prominent 버튼.
struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let description: String
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: systemImage)
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(spacing: 6) {
                Text(title).font(.title2.bold())
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            Button(buttonTitle, action: action)
                .font(.body.weight(.medium))
                .buttonStyle(.glassProminent)
        }
        .padding(.horizontal, 40)
    }
}
