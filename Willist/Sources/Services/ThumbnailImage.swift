import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// 원본 이미지를 목록에 쓸 작은 JPEG 로 줄인다.
nonisolated enum ThumbnailImage {
    /// 표시 크기 56pt @3x. 꽉 채워 자르므로 짧은 변이 기준이다.
    static let shortSide = 168.0
    /// 지나치게 긴 이미지의 긴 변 제한
    static let maxLongSide = 1024.0

    /// 메인 스레드 밖에서 줄인다. 이미지가 아니면 nil.
    @concurrent
    static func make(from data: Data) async -> Data? {
        downsample(data)
    }

    static func downsample(_ data: Data) -> Data? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
              width > 0, height > 0
        else { return nil }

        let scale = min(1, shortSide / min(width, height))
        let longSide = min((max(width, height) * scale).rounded(.up), maxLongSide)
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: longSide,
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options),
              let opaque = flattenOnWhite(image)
        else { return nil }
        return jpeg(opaque)
    }

    /// JPEG 는 투명도가 없어 투명한 부분이 검게 나온다. 흰 배경에 얹는다.
    private static func flattenOnWhite(_ image: CGImage) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              )
        else { return nil }
        let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        context.fill(rect)
        context.draw(image, in: rect)
        return context.makeImage()
    }

    private static func jpeg(_ image: CGImage) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }
}
