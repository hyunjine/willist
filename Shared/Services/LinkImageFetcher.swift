import Foundation
import LinkPresentation
import UniformTypeIdentifiers

/// LinkPresentation 으로 페이지의 대표 이미지를 가져온다.
enum LinkImageFetcher {
    /// 재시도하지 않으므로 느린 페이지도 기다려 준다.
    private static let timeout: TimeInterval = 30

    static func fetch(_ url: URL) async throws -> Data? {
        try Task.checkCancellation()
        // cancel() 은 어느 스레드에서 불러도 되지만 Sendable 표시가 없다.
        nonisolated(unsafe) let provider = LPMetadataProvider()
        provider.timeout = timeout
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                // 완료 핸들러는 백그라운드 큐에서 불린다.
                provider.startFetchingMetadata(for: url) { @Sendable metadata, error in
                    // 파비콘(iconProvider)으로 대신하지 않는다.
                    guard let image = metadata?.imageProvider else {
                        if let error { continuation.resume(throwing: error) } else { continuation.resume(returning: nil) }
                        return
                    }
                    _ = image.loadDataRepresentation(for: .image) { @Sendable data, error in
                        if let error { continuation.resume(throwing: error) } else { continuation.resume(returning: data) }
                    }
                }
            }
        } onCancel: {
            provider.cancel()
        }
    }
}
