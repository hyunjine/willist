import Foundation
import LinkPresentation

/// LinkPresentation 으로 페이지 제목만 가져온다. 이미지는 받지 않아 빠르다.
enum LinkTitleFetcher {
    private static let timeout: TimeInterval = 10

    static func fetch(_ url: URL) async throws -> String? {
        try Task.checkCancellation()
        // cancel() 은 어느 스레드에서 불러도 되지만 Sendable 표시가 없다.
        nonisolated(unsafe) let provider = LPMetadataProvider()
        provider.timeout = timeout
        provider.shouldFetchSubresources = false
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                // 완료 핸들러는 백그라운드 큐에서 불린다.
                provider.startFetchingMetadata(for: url) { @Sendable metadata, error in
                    if let error { continuation.resume(throwing: error) } else { continuation.resume(returning: metadata?.title) }
                }
            }
        } onCancel: {
            provider.cancel()
        }
    }
}
