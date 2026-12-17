import Foundation

/// UniversalHID digitizer report 9. Wire layout cross-checked against
/// https://github.com/TuringSoftware/Marionette/blob/854290c/Docs/protocol/apple-screen-sharing.md#touches-0x26
public struct AppleDirectTouch: Sendable, Equatable {
    public enum Phase: Sendable { case touching, lifted, cancelled }
    public struct Contact: Sendable, Equatable {
        public let id: UInt8
        public var phase: Phase
        private let x: UInt16
        private let y: UInt16

        public init?(id: UInt8, x: Double, y: Double, phase: Phase = .touching) {
            guard id < 5, x.isFinite, y.isFinite else { return nil }
            func coordinate(_ value: Double) -> UInt16 {
                UInt16(min(1, max(0, value)) * 65535)
            }
            self.id = id
            self.phase = phase
            self.x = coordinate(x)
            self.y = coordinate(y)
        }

        fileprivate var bytes: [UInt8] {
            [id | (phase == .touching ? 0xc0 : 0),
             UInt8(truncatingIfNeeded: x), UInt8(x >> 8),
             UInt8(truncatingIfNeeded: y), UInt8(y >> 8)]
        }
    }

    public let displayID: UInt32
    public let contacts: [Contact]

    public init?(displayID: UInt32, contacts: [Contact]) {
        guard (1...5).contains(contacts.count),
              Set(contacts.map(\.id)).count == contacts.count else { return nil }
        self.displayID = displayID
        self.contacts = contacts.sorted { $0.id < $1.id }
    }

    public func continues(_ earlier: Self) -> Bool {
        displayID == earlier.displayID && contacts.count == earlier.contacts.count &&
        zip(contacts, earlier.contacts).allSatisfy {
            $0.id == $1.id && $0.phase == .touching && $1.phase == .touching
        }
    }

    public var report: Data {
        var bytes = Data(count: 58)
        bytes[0] = 9
        bytes[1] = UInt8(contacts.count)
        bytes[2] = 5
        for (slot, contact) in contacts.enumerated() {
            let start = 3 + slot * 5
            bytes.replaceSubrange(start..<(start + 5), with: contact.bytes)
            if contact.phase == .cancelled {
                let bit = 53 * 8 + 30 + slot
                bytes[bit / 8] |= 1 << (bit % 8)
            }
        }
        return bytes
    }
}
