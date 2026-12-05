import XCTest
import RFBProtocol
@testable import RFBTransport

/// KDE's Desktop Sharing presses the key a keysym is on and never Shift, so
/// a character that needs Shift is sent to it with Shift; and it reads and
/// writes its clipboard text as UTF-8.
final class ShiftingKeyboardTests: XCTestCase {

    private typealias Key = ShiftingKeyboard.Key
    private static let shift: UInt32 = 0xFFE1

    private static func down(_ keysym: UInt32) -> Key { Key(down: true, keysym: keysym) }
    private static func up(_ keysym: UInt32) -> Key { Key(down: false, keysym: keysym) }

    // MARK: - Keys

    func testACharacterThatNeedsShiftGetsIt() {
        var keyboard = ShiftingKeyboard()
        XCTAssertEqual(keyboard.keys(down: true, keysym: 0x25), [Self.down(Self.shift), Self.down(0x25)])   // %
        XCTAssertEqual(keyboard.keys(down: false, keysym: 0x25), [Self.up(0x25), Self.up(Self.shift)])
        XCTAssertEqual(keyboard.keys(down: true, keysym: 0x54), [Self.down(Self.shift), Self.down(0x54)])   // T
        XCTAssertEqual(keyboard.keys(down: false, keysym: 0x54), [Self.up(0x54), Self.up(Self.shift)])
        // The Unicode keysym of an ASCII character is that character.
        XCTAssertEqual(
            keyboard.keys(down: true, keysym: 0x0100_003E),   // >
            [Self.down(Self.shift), Self.down(0x0100_003E)])
    }

    func testACharacterThatNeedsNoShiftGoesAsItIs() {
        var keyboard = ShiftingKeyboard()
        // t, 5, ".", space, Return, é and the left arrow; and "<", which X
        // keeps on the key beside the left Shift, without Shift, on US
        // keyboards as well as European ones.
        for keysym: UInt32 in [0x74, 0x35, 0x2E, 0x20, 0xFF0D, 0xE9, 0xFF51, 0x3C, 0x0100_003C] {
            XCTAssertEqual(keyboard.keys(down: true, keysym: keysym), [Self.down(keysym)])
            XCTAssertEqual(keyboard.keys(down: false, keysym: keysym), [Self.up(keysym)])
        }
    }

    func testACapitalLetterAUSKeyboardLacksGetsShift() {
        var keyboard = ShiftingKeyboard()
        for keysym: UInt32 in [0xDC, 0xC7, 0x0100_015E, 0x0100_011E] {   // Ü Ç Ş Ğ
            XCTAssertEqual(keyboard.keys(down: true, keysym: keysym), [Self.down(Self.shift), Self.down(keysym)])
            XCTAssertEqual(keyboard.keys(down: false, keysym: keysym), [Self.up(keysym), Self.up(Self.shift)])
        }
        // × is no letter, and ß, ş and ğ are small letters.
        for keysym: UInt32 in [0xD7, 0xDF, 0x0100_015F, 0x0100_011F] {
            XCTAssertEqual(keyboard.keys(down: true, keysym: keysym), [Self.down(keysym)])
            XCTAssertEqual(keyboard.keys(down: false, keysym: keysym), [Self.up(keysym)])
        }
    }

    func testAShiftThatIsHeldIsNotPressedAgain() {
        var keyboard = ShiftingKeyboard()
        XCTAssertEqual(keyboard.keys(down: true, keysym: 0xFFE2), [Self.down(0xFFE2)])
        XCTAssertEqual(keyboard.keys(down: true, keysym: 0x3E), [Self.down(0x3E)])   // >
        XCTAssertEqual(keyboard.keys(down: false, keysym: 0x3E), [Self.up(0x3E)])
        XCTAssertEqual(keyboard.keys(down: false, keysym: 0xFFE2), [Self.up(0xFFE2)])
        // Held, Shift goes with a key that needs none too: Shift-Tab.
        _ = keyboard.keys(down: true, keysym: Self.shift)
        XCTAssertEqual(keyboard.keys(down: true, keysym: 0xFF09), [Self.down(0xFF09)])
    }

    func testARepeatingKeyIsShiftedOnce() {
        var keyboard = ShiftingKeyboard()
        _ = keyboard.keys(down: true, keysym: 0x7C)   // |
        XCTAssertEqual(keyboard.keys(down: true, keysym: 0x7C), [Self.down(0x7C)])
        XCTAssertEqual(keyboard.keys(down: false, keysym: 0x7C), [Self.up(0x7C), Self.up(Self.shift)])
    }

    func testTwoShiftedKeysDownTogetherShareOneShift() {
        var keyboard = ShiftingKeyboard()
        _ = keyboard.keys(down: true, keysym: 0x41)   // A
        XCTAssertEqual(keyboard.keys(down: true, keysym: 0x42), [Self.down(0x42)])   // B
        XCTAssertEqual(keyboard.keys(down: false, keysym: 0x41), [Self.up(0x41)])
        XCTAssertEqual(keyboard.keys(down: false, keysym: 0x42), [Self.up(0x42), Self.up(Self.shift)])
    }

    func testAKeyWithoutShiftLetsGoOfTheShiftOfOneStillDown() {
        var keyboard = ShiftingKeyboard()
        _ = keyboard.keys(down: true, keysym: 0x41)   // A, still down
        XCTAssertEqual(keyboard.keys(down: true, keysym: 0x62), [Self.up(Self.shift), Self.down(0x62)])   // b
        XCTAssertEqual(keyboard.keys(down: false, keysym: 0x41), [Self.up(0x41)])
        XCTAssertEqual(keyboard.keys(down: false, keysym: 0x62), [Self.up(0x62)])
    }

    // MARK: - Knowing it by its name

    func testKDEDesktopSharingIsKnownByTheNameItGivesItsDesktop() {
        for name in [
            "demo@workstation (shared desktop)",
            "jo@laptop.local (freigegebene Arbeitsfläche)",
            "ayse@workstation (paylaşılan masaüstü)",
        ] {
            XCTAssertTrue(ShiftingKeyboard.isKDEDesktopSharing(name: name), name)
        }
        // TigerVNC, TurboVNC, x11vnc, wayvnc, UltraVNC and QEMU name theirs
        // otherwise, as does a Mac.
        for name in [
            "workstation:1 (demo)", "TurboVNC: workstation:1 (demo)", "x11vnc", "WayVNC",
            "DESKTOP-1 ( 192.168.1.20 )", "QEMU (vm)", "Jo's Mac mini",
            "demo@workstation", "@workstation (shared desktop)", "demo@ (shared desktop)",
            "me and you@workstation (shared desktop)", "a@b@c (shared desktop)", "demo@workstation ()",
        ] {
            XCTAssertFalse(ShiftingKeyboard.isKDEDesktopSharing(name: name), name)
        }
    }

    // MARK: - Over a connection

    func testKDEDesktopSharingGetsTheShiftItLeavesOut() async throws {
        let (session, connection) = try await connect(name: "demo@workstation (shared desktop)")
        try await session.sendKeyEvent(downFlag: true, key: 0x25)
        try await session.sendInputEvents([.key(downFlag: false, key: 0x25)])
        let expected = Self.key(true, Self.shift) + Self.key(true, 0x25)
            + Self.key(false, 0x25) + Self.key(false, Self.shift)
        let sent = await connection.sentBytes()
        XCTAssertTrue(Self.contains(expected, in: sent))
        await session.disconnect()
    }

    func testAKeyPressedOnAKeyboardGoesAsItIs() async throws {
        // It comes with its place, and with the Shift its user held for it:
        // "+" on a German keyboard has none, and gets none here.
        let (session, connection) = try await connect(name: "demo@workstation (shared desktop)")
        try await session.sendInputEvents([
            .physicalKey(downFlag: true, key: 0x2B, keyCode: 30),
            .physicalKey(downFlag: false, key: 0x2B, keyCode: 30),
        ])
        let sent = await connection.sentBytes()
        XCTAssertTrue(Self.contains(Self.key(true, 0x2B) + Self.key(false, 0x2B), in: sent))
        XCTAssertFalse(Self.contains(Self.key(true, Self.shift), in: sent))
        await session.disconnect()
    }

    func testAnotherServerGetsTheCharacterAlone() async throws {
        let (session, connection) = try await connect(name: "workstation:1 (demo)")
        try await session.sendKeyEvent(downFlag: true, key: 0x25)
        try await session.sendInputEvents([.key(downFlag: false, key: 0x25)])
        let sent = await connection.sentBytes()
        XCTAssertTrue(Self.contains(Self.key(true, 0x25) + Self.key(false, 0x25), in: sent))
        XCTAssertFalse(Self.contains(Self.key(true, Self.shift), in: sent))
        await session.disconnect()
    }

    func testKDEDesktopSharingGetsClipboardTextInUTF8() async throws {
        let (session, connection) = try await connect(name: "demo@workstation (shared desktop)")
        try await session.sendClipboardText("çğış €")
        let sent = await connection.sentBytes()
        XCTAssertTrue(Self.contains(Data([6, 0, 0, 0, 0, 0, 0, 12]) + Data("çğış €".utf8), in: sent))
        await session.disconnect()

        // Anything else gets Latin-1, as the specification has it.
        let other = try await connect(name: "workstation:1 (demo)")
        try await other.session.sendClipboardText("ç")
        let sentToOther = await other.connection.sentBytes()
        XCTAssertTrue(Self.contains(Data([6, 0, 0, 0, 0, 0, 0, 1, 0xE7]), in: sentToOther))
        await other.session.disconnect()
    }

    func testClipboardTextKDEDesktopSharingCutShortKeepsWhatArrivedWhole() {
        // krfb sends UTF-8, as many bytes of it as the text has UTF-16
        // units: here the end of "€" and what follows it are left out.
        let text = "Copied there: çğış € 5940"
        let sent = Data(Data(text.utf8).prefix(text.utf16.count))
        XCTAssertEqual(TransportSession.utf8CutTextCutShort(sent), "Copied there: çğış ")
        XCTAssertEqual(TransportSession.utf8CutTextCutShort(Data("Copied there".utf8)), "Copied there")
        XCTAssertEqual(TransportSession.utf8CutTextCutShort(Data()), "")
        // Not UTF-8 at all: read as the other servers' is.
        XCTAssertEqual(TransportSession.utf8CutTextCutShort(Data([0x80, 0x20, 0xE9, 0x97, 0x41, 0x42])), "€ é—AB")
    }

    // MARK: - Helpers

    private static func key(_ down: Bool, _ keysym: UInt32) -> Data {
        ClientMessage.keyEvent(downFlag: down, key: keysym).serialize()
    }

    private func connect(name: String) async throws -> (session: TransportSession, connection: ScriptedRFBConnection) {
        let connection = ScriptedRFBConnection()
        var script = Data("RFB 003.008\n".utf8)
        script.append(contentsOf: [1, SecurityType.none.rawValue])
        script.append(contentsOf: [0, 0, 0, 0])
        script.append(contentsOf: [0x02, 0x80, 0x01, 0xE0])   // 640 by 480
        script.append(PixelFormat.bgra8888.wireBytes())
        let nameBytes = Data(name.utf8)
        script.append(contentsOf: withUnsafeBytes(of: UInt32(nameBytes.count).bigEndian) { Array($0) })
        script.append(nameBytes)
        await connection.enqueueServerBytes(script)
        let session = TransportSession(
            host: "desktop.test", port: 5900, password: "",
            preferredEncodings: [.raw], connection: connection)
        try await session.connect()
        return (session, connection)
    }

    private static func contains(_ pattern: Data, in data: Data) -> Bool {
        let pattern = [UInt8](pattern)
        let bytes = [UInt8](data)
        guard !pattern.isEmpty, pattern.count <= bytes.count else { return false }
        return (0...(bytes.count - pattern.count)).contains { Array(bytes[$0..<($0 + pattern.count)]) == pattern }
    }
}
