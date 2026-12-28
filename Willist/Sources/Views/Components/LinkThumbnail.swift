import SwiftUI

/// 링크 썸네일 56×56. 이미지가 없거나 읽을 수 없으면 링크 아이콘을 보여 준다.
struct LinkThumbnail: View {
    let data: Data?

    private static let shape = RoundedRectangle(cornerRadius: 10)

    var body: some View {
        content
            .frame(width: 56, height: 56)
            .clipShape(Self.shape)
            .overlay { Self.shape.strokeBorder(Color(.separator), lineWidth: 0.5) }
            .accessibilityHidden(true)
    }

    @ViewBuilder private var content: some View {
        if let data, let image = ThumbnailImageCache.image(for: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                Color(.tertiarySystemFill)
                Image(systemName: "link")
                    .font(.system(size: 22))
                    .foregroundStyle(Color(.tertiaryLabel))
            }
        }
    }
}

/// 스크롤할 때 다시 디코딩하지 않도록 디코딩한 이미지를 들고 있는다.
private enum ThumbnailImageCache {
    private static let cache: NSCache<NSData, UIImage> = {
        let cache = NSCache<NSData, UIImage>()
        cache.countLimit = 200
        return cache
    }()

    static func image(for data: Data) -> UIImage? {
        let key = data as NSData
        if let image = cache.object(forKey: key) { return image }
        guard let image = UIImage(data: data)?.preparingForDisplay() else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}

#Preview {
    HStack {
        LinkThumbnail(data: nil)
        LinkThumbnail(data: UIImage(systemName: "tshirt.fill")?.pngData())
    }
}
