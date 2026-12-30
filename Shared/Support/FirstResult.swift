/// 시간 안에 끝난 결과. 늦거나 실패하거나 취소되면 nil.
/// TaskGroup 은 취소에 반응하지 않는 작업까지 기다리므로 쓰지 않는다.
func firstResult<Value: Sendable>(
    within timeout: Duration, _ operation: @escaping () async throws -> Value?
) async -> Value? {
    let (stream, continuation) = AsyncStream.makeStream(of: Value?.self)
    let work = Task { continuation.yield(try? await operation()) }
    let timer = Task {
        try? await Task.sleep(for: timeout)
        continuation.yield(nil)
    }
    defer {
        work.cancel()
        timer.cancel()
    }
    for await result in stream { return result }
    return nil
}
