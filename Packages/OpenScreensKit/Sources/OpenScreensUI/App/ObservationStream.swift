import Observation

/// Calls `handle` with the current value of `read()` and again whenever any
/// `@Observable` property it read changes, until the enclosing task is
/// cancelled or `handle` returns `false`.
///
/// Uses `Observation.Observations` on macOS 26+ and iOS 26+, falling back to
/// `withObservationTracking` on macOS 15.
@MainActor
func observeValues<Value: Sendable>(
    _ read: @escaping @MainActor @Sendable () -> Value,
    handle: @MainActor (Value) async -> Bool
) async {
    if #available(macOS 26.0, *) {
        for await value in Observations({ read() }) {
            guard await handle(value) else { return }
        }
    } else {
        await observeWithTracking(read, handle: handle)
    }
}

/// Fallback observation loop for macOS 15, exposed internally so tests can
/// exercise it even when running on macOS 26+.
@MainActor
func observeWithTracking<Value>(
    _ read: @MainActor () -> Value,
    handle: @MainActor (Value) async -> Bool
) async {
    while !Task.isCancelled {
        let signal = ObservationSignal()
        let value = withObservationTracking {
            read()
        } onChange: {
            // `onChange` fires on `willSet`; hopping asynchronously onto the
            // main actor lets the write finish and coalesces writes made in
            // the same turn before the next read.
            Task { @MainActor in
                signal.trigger()
            }
        }
        guard await handle(value) else { return }
        await signal.wait()
    }
}

/// One-shot signal bridging `withObservationTracking`'s callback and task
/// cancellation into a single suspension point on the main actor.
@MainActor
private final class ObservationSignal {
    private var isTriggered = false
    private var continuation: CheckedContinuation<Void, Never>?

    func trigger() {
        isTriggered = true
        continuation?.resume()
        continuation = nil
    }

    func wait() async {
        guard !isTriggered, !Task.isCancelled else { return }
        await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                if isTriggered || Task.isCancelled {
                    continuation.resume()
                } else {
                    self.continuation = continuation
                }
            }
        } onCancel: {
            Task { @MainActor in
                self.trigger()
            }
        }
    }
}
