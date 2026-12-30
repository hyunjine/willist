import SwiftUI

/// 카테고리 상세의 링크 한 줄.
/// 왼쪽 원을 탭하면 `onToggle`, 나머지를 탭하면 `onOpen` 이 불린다.
/// 원의 탭 영역이 카드 가장자리까지 닿도록 여백을 직접 갖는다 (List 여백은 0).
struct WishItemRow: View {
    let item: WishItem
    let onToggle: () -> Void
    let onOpen: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 0) {
            CheckCircle(
                isOn: item.isPurchased,
                hitInsets: EdgeInsets(top: 12, leading: 17, bottom: 12, trailing: 13),
                action: onToggle
            )
            Button(action: onOpen) { link }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibilityText)
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        }
        .listRowInsets(EdgeInsets())
        .alignmentGuide(.listRowSeparatorTrailing) { $0[.trailing] - 16 }
    }

    private var link: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(name)
                    .font(.body)
                    .foregroundStyle(item.isPurchased ? .secondary : .primary)
                Text(domain)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(dateLine)
                    .font(.footnote)
                    .lineLimit(isLargeText ? nil : 1)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(isLargeText ? 2 : 1)
            .frame(maxWidth: .infinity, alignment: .leading)
            LinkThumbnail(data: item.thumbnail)
                .opacity(item.isPurchased ? 0.5 : 1)
        }
        .padding(.vertical, 13)
        .padding(.trailing, 16)
        .contentShape(.rect)
    }

    /// 손쉬운 사용 글자 크기에서는 한 줄에 거의 들어가지 않아 줄을 더 쓴다.
    private var isLargeText: Bool { dynamicTypeSize.isAccessibilitySize }

    private var name: String { item.title ?? LinkURL.displayAddress(item.url) }
    private var domain: String { LinkURL.domain(item.url) }
    private var dateLine: String { WishDateText.line(createdAt: item.createdAt, purchasedAt: item.purchasedAt) }

    private var accessibilityText: String {
        [name, domain, dateLine].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

#Preview {
    List {
        WishItemRow(item: WishItem(url: URL(string: "https://nike.com/kr")!, title: "에어포스 1 '07"), onToggle: {}, onOpen: {})
        WishItemRow(item: WishItem(url: URL(string: "https://uniqlo.com/2")!, purchasedAt: .now), onToggle: {}, onOpen: {})
    }
}
