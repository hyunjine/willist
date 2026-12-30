import SwiftUI

/// 카테고리 썸네일 (디자인 `Category Card`). 이모지 3개를 배경색 위에 늘어놓는다.
/// 고르는 중에는 sparkles, 없으면 bag 아이콘을 보여 준다. 너비에 맞춰 비율대로 커진다.
struct CategoryThumbnailView: View {
    let thumbnail: CategoryThumbnail?
    let isGenerating: Bool

    /// 디자인의 크기. 아래 숫자는 모두 이 크기가 기준이다.
    private static let size = CGSize(width: 179, height: 134)
    private static let emojis: [(size: CGFloat, center: CGPoint, angle: Double)] = [
        (80, CGPoint(x: 89.5, y: 67), 0),
        (46, CGPoint(x: 34, y: 93.6), -8),
        (46, CGPoint(x: 141.6, y: 34), 8),
    ]

    var body: some View {
        GeometryReader { proxy in
            let scale = proxy.size.width / Self.size.width
            ZStack {
                if let thumbnail {
                    thumbnail.tint.color
                    // 대표 이모지가 맨 위에 오도록 뒤에서부터 그린다.
                    ForEach(Self.emojis.indices.reversed(), id: \.self) { index in
                        emoji(thumbnail.emojis[index], at: index, scale: scale)
                    }
                } else {
                    Color(.tertiarySystemFill)
                    placeholder(scale: scale)
                }
            }
            .animation(.smooth, value: thumbnail)
            .animation(.smooth, value: isGenerating)
        }
        .aspectRatio(Self.size, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 20))
        .accessibilityHidden(true)
    }

    private func emoji(_ emoji: Character, at index: Int, scale: CGFloat) -> some View {
        let layout = Self.emojis[index]
        return Text(String(emoji))
            .font(.system(size: layout.size * scale))
            .fixedSize()
            .rotationEffect(.degrees(layout.angle))
            .position(x: layout.center.x * scale, y: layout.center.y * scale)
            .transition(.scale(scale: 0.8).combined(with: .opacity))
    }

    private func placeholder(scale: CGFloat) -> some View {
        Image(systemName: isGenerating ? "sparkles" : "bag")
            .font(.system(size: 34 * scale))
            .foregroundStyle(.tertiary)
            .symbolEffect(.pulse, isActive: isGenerating)
            .contentTransition(.symbolEffect(.replace))
    }
}

extension CategoryThumbnail.Tint {
    var color: Color {
        let (light, dark) = switch self {
        case .red: (0xFFE1DF, 0x4B2A29)
        case .orange: (0xFFE8CF, 0x4A3523)
        case .yellow: (0xFFF3C4, 0x453D1F)
        case .green: (0xDDF3DD, 0x27402B)
        case .mint: (0xD3F1EE, 0x20403E)
        case .blue: (0xD9EAFF, 0x233750)
        case .purple: (0xEBE0FB, 0x392D4E)
        case .brown: (0xEFE5DA, 0x40352B)
        }
        return Color(UIColor { UIColor(rgb: $0.userInterfaceStyle == .dark ? dark : light) })
    }
}

private extension UIColor {
    nonisolated convenience init(rgb: Int) {
        self.init(
            red: CGFloat(rgb >> 16 & 0xFF) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255, alpha: 1
        )
    }
}

#Preview {
    ScrollView {
        LazyVGrid(columns: [GridItem(), GridItem()]) {
            ForEach(CategoryThumbnail.Tint.allCases, id: \.self) { tint in
                CategoryThumbnailView(thumbnail: CategoryThumbnail(emojis: "👕👖🧢", tint: tint), isGenerating: false)
            }
            CategoryThumbnailView(thumbnail: nil, isGenerating: true)
            CategoryThumbnailView(thumbnail: nil, isGenerating: false)
        }
        .padding()
    }
}
