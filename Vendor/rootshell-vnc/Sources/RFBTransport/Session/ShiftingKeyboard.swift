import Foundation

/// Key events for KDE's Desktop Sharing (krfb), which presses the key a
/// keysym is on and never Shift.
///
/// Sent "%", krfb presses the key with "5" on it, and "5" is typed; sent
/// "T", "t". A viewer with a keyboard holds Shift down for those itself, but
/// text typed from an on-screen keyboard, as a password or with Type Text
/// comes as characters, with no Shift. Seen with krfb 25.04 on X11, where
/// TigerVNC's viewer, which sends the Shift it is typed with, types right.
///
/// So for krfb a character that needs Shift goes with Shift pressed around
/// it, unless a Shift is down already, as for QEMU's console (see
/// `QEMUKeyboard`): a character of a US keyboard as that keyboard types it,
/// and a capital letter it has no key for, such as "Ç" or "Ü", with Shift,
/// as on the keyboards that have one. Everything else goes as it is.
///
/// Only characters that come without a key are given Shift. A key pressed
/// on a keyboard comes with its place and the Shift its user held for it,
/// and is left alone: the user's keyboard and the remote desktop's usually
/// share a layout, and a US keyboard's idea of Shift would be wrong for
/// "+" on a German one.
struct ShiftingKeyboard: Sendable {

    struct Key: Sendable, Equatable {
        var down: Bool
        var keysym: UInt32
    }

    /// The Shift keys that are down, by keysym.
    private var shiftsDown: Set<UInt32> = []
    /// The characters that went down with the Shift added here, until they
    /// go up. The Shift goes up with the last of them.
    private var shiftedByUs: Set<UInt32> = []

    /// What to send for a key going down or up, in order.
    mutating func keys(down: Bool, keysym: UInt32) -> [Key] {
        let key = Key(down: down, keysym: keysym)
        if Self.shiftKeysyms.contains(keysym) {
            if down {
                shiftsDown.insert(keysym)
            } else {
                shiftsDown.remove(keysym)
            }
            return [key]
        }
        guard down else {
            guard shiftedByUs.remove(keysym) != nil, shiftedByUs.isEmpty else { return [key] }
            return [key, Key(down: false, keysym: Self.shiftKeysym)]
        }
        if shiftsDown.isEmpty, Self.needsShift(keysym) {
            // A key that repeats goes down again with the Shift still held.
            let pressesShift = shiftedByUs.isEmpty
            shiftedByUs.insert(keysym)
            return pressesShift ? [Key(down: true, keysym: Self.shiftKeysym), key] : [key]
        }
        if !shiftedByUs.isEmpty {
            // A key that needs no Shift goes down while one that did is still
            // down: the Shift goes up first, or it would apply to this one.
            shiftedByUs.removeAll()
            return [Key(down: false, keysym: Self.shiftKeysym), key]
        }
        return [key]
    }

    /// Whether the character a keysym types needs Shift.
    static func needsShift(_ keysym: UInt32) -> Bool {
        if let key = QEMUKeyboard.usKey(for: keysym) {
            // krfb looks a keysym up with XKeysymToKeycode, which picks a key
            // that types it without Shift when there is one. X gives "<" the
            // key European keyboards have beside the left Shift, on US
            // keyboards as well, so "<" typed with Shift came out as ">".
            return key.shift && keysym & 0x00FF_FFFF != Self.lessThan
        }
        let codePoint: UInt32
        if keysym & 0xFF00_0000 == 0x0100_0000 {
            codePoint = keysym & 0x00FF_FFFF
        } else if (0xA0...0xFF).contains(keysym) {
            // Latin-1 keysyms are the characters themselves.
            codePoint = keysym
        } else {
            return false
        }
        guard let scalar = Unicode.Scalar(codePoint) else { return false }
        return scalar.properties.isUppercase
            && scalar.properties.lowercaseMapping != String(Character(scalar))
    }

    /// Whether a desktop is KDE's Desktop Sharing, by its name. krfb names
    /// it "user@host (shared desktop)", with the words in brackets in the
    /// language of the desktop.
    static func isKDEDesktopSharing(name: String) -> Bool {
        guard name.hasSuffix(")"), let open = name.range(of: " (") else { return false }
        let words = name[open.upperBound..<name.index(before: name.endIndex)]
        let account = name[..<open.lowerBound].split(separator: "@", omittingEmptySubsequences: false)
        return !words.isEmpty
            && account.count == 2
            && account.allSatisfy { !$0.isEmpty && !$0.contains(" ") }
    }

    private static let shiftKeysym: UInt32 = 0xFFE1
    private static let lessThan: UInt32 = 0x3C
    private static let shiftKeysyms: Set<UInt32> = [0xFFE1, 0xFFE2]
}
