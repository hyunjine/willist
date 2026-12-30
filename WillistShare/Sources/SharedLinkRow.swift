import SwiftUI

/// 공유로 받은 링크의 도메인 · 주소와 대표 이미지. 고칠 수 없다.
struct SharedLinkRow: View {
    let link: ShareSaveModel.Link
    let thumbnail: Data?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                text
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            LinkThumbnail(data: thumbnail)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var text: some View {
        switch link {
        case .loading:
            // 링크를 읽는 짧은 동안 행의 높이만 잡아 둔다.
            Text(" ").font(.body)
            Text(" ").font(.subheadline)
        case .found(let url):
            Text(LinkURL.domain(url))
                .font(.body)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
            Text("\(url.scheme ?? "https")://\(LinkURL.displayAddress(url))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        case .missing:
            Text("링크를 찾지 못했어요")
                .font(.body)
            Text("웹 페이지나 링크가 든 글을 공유해 주세요.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    Form {
        SharedLinkRow(link: .found(URL(string: "https://nike.com/kr/t/air-force-1-07")!), thumbnail: nil)
        SharedLinkRow(link: .missing, thumbnail: nil)
    }
}
