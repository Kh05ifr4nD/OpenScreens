import Foundation
import XCTest
@testable import RFBProtocol

final class AppleHIDReportTests: XCTestCase {
    private func frame(_ bytes: Data, mask: UInt8 = 2) -> Data? {
        var bitmap = Data(count: 16)
        bitmap[4] = mask
        return MessageWriter.writeAppleHIDReport(bytes, displayID: 0x12345678,
            capabilities: AppleServerCapabilities(serverFlags: 0, serverCommandBitmap: bitmap))
    }

    func testWireLayout() {
        XCTAssertEqual(frame(Data([0xaa, 0xbb])), Data([
            38, 0, 18, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0,
            0x78, 0x56, 0x34, 0x12, 2, 0, 0xaa, 0xbb
        ]))
    }

    func testRequiresCommandAndBoundedPayload() {
        XCTAssertNil(frame(Data([1]), mask: 0xfd))
        XCTAssertNil(frame(Data()))
        XCTAssertNil(frame(Data(count: 65516)))
        XCTAssertEqual(frame(Data(count: 65515))?.count, 65535)
    }

    func testDigitizerContact() throws {
        let finger = try XCTUnwrap(AppleDirectTouch.Contact(id: 0, x: 1, y: 0.5))
        let down = try XCTUnwrap(AppleDirectTouch(displayID: 7, contacts: [finger]))
        XCTAssertEqual(down.report, Data([9, 1, 5, 0xc0, 255, 255, 255, 127] + Array(repeating: 0, count: 50)))
        var lifted = finger
        lifted.phase = .lifted
        let up = try XCTUnwrap(AppleDirectTouch(displayID: 7, contacts: [lifted]))
        var expected = down.report
        expected[3] = 0
        XCTAssertEqual(up.report, expected)
        XCTAssertFalse(up.continues(down))
        XCTAssertNil(AppleDirectTouch.Contact(id: 0, x: .nan, y: 0))
        XCTAssertNil(AppleDirectTouch(displayID: 7, contacts: [finger, finger]))
        let other = try XCTUnwrap(AppleDirectTouch.Contact(id: 2, x: 0, y: 0, phase: .cancelled))
        let two = try XCTUnwrap(AppleDirectTouch(displayID: 7, contacts: [other, finger]))
        XCTAssertEqual(two.report[8], 2)
        XCTAssertEqual(two.report[56], 128)
        XCTAssertFalse(two.continues(down))
    }
}
