import Observation
import Testing
@testable import OpenScreensUI

@Observable
private final class ObservedBox {
    var first = 0
    var second = "a"
}

private final class ObservationLog {
    var ints: [Int] = []
    var strings: [String] = []
}

@Suite struct ObservationStreamTests {
    @Test func trackingEmitsInitialValueAndSubsequentChanges() async {
        let box = ObservedBox()
        let log = ObservationLog()

        let task = Task {
            await observeWithTracking {
                box.first
            } handle: { value in
                log.ints.append(value)
                return log.ints.count < 3
            }
        }

        while log.ints.count < 1 {
            await Task.yield()
        }
        box.first = 1
        while log.ints.count < 2 {
            await Task.yield()
        }
        box.first = 2

        await task.value
        #expect(log.ints == [0, 1, 2])
    }

    @Test func trackingCoalescesSameTurnWrites() async {
        let box = ObservedBox()
        let log = ObservationLog()

        let task = Task {
            await observeWithTracking {
                "\(box.first)-\(box.second)"
            } handle: { value in
                log.strings.append(value)
                return log.strings.count < 2
            }
        }

        while log.strings.count < 1 {
            await Task.yield()
        }
        // Two properties mutated synchronously in the same main-actor turn
        // should be observed together once the write finishes.
        box.first = 7
        box.second = "b"

        await task.value
        #expect(log.strings == ["0-a", "7-b"])
    }

    @Test func trackingStopsWhenTaskIsCancelled() async {
        let box = ObservedBox()
        let log = ObservationLog()

        let task = Task {
            await observeWithTracking {
                box.first
            } handle: { value in
                log.ints.append(value)
                return true
            }
        }

        while log.ints.isEmpty {
            await Task.yield()
        }
        task.cancel()
        await task.value
        #expect(log.ints == [0])
    }
}
