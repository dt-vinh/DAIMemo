import Foundation

/// Cancellable 500ms debounce helper for note autosave (PRD §11.1, AC18).
@MainActor
final class DebounceTask {
    private var task: Task<Void, Never>?

    func schedule(delayMilliseconds: UInt64 = 500, action: @escaping @MainActor () async -> Void) {
        task?.cancel()
        task = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: delayMilliseconds * 1_000_000)
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            await action()
            self?.task = nil
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }
}
