#if os(macOS)
import AppKit
import Testing
@testable import OpenScreensUI

@Suite("Session window tabbing")
struct SessionWindowTabbingTests {
    private final class Marker {}

    @Test func tabbingModeFollowsTheSetting() {
        #expect(SessionWindowTabbing.tabbingMode(opensInTabs: false) == .automatic)
        #expect(SessionWindowTabbing.tabbingMode(opensInTabs: true) == .preferred)
    }

    @Test func preferredHostWindowPicksTheFrontmostVisibleSessionWindow() {
        let markers = (0..<6).map { _ in Marker() }
        let newWindow = ObjectIdentifier(markers[0])
        let library = ObjectIdentifier(markers[1])
        let minimized = ObjectIdentifier(markers[2])
        let hidden = ObjectIdentifier(markers[3])
        let frontSession = ObjectIdentifier(markers[4])
        let backSession = ObjectIdentifier(markers[5])
        defer { _ = markers }

        let ordered: [SessionWindowTabbing.CandidateWindow] = [
            .init(id: library, tabbingIdentifier: "library", isVisible: true, isMiniaturized: false),
            .init(id: newWindow, tabbingIdentifier: SessionWindowTabbing.identifier, isVisible: true, isMiniaturized: false),
            .init(id: minimized, tabbingIdentifier: SessionWindowTabbing.identifier, isVisible: true, isMiniaturized: true),
            .init(id: hidden, tabbingIdentifier: SessionWindowTabbing.identifier, isVisible: false, isMiniaturized: false),
            .init(id: frontSession, tabbingIdentifier: SessionWindowTabbing.identifier, isVisible: true, isMiniaturized: false),
            .init(id: backSession, tabbingIdentifier: SessionWindowTabbing.identifier, isVisible: true, isMiniaturized: false),
        ]

        #expect(SessionWindowTabbing.preferredHostWindow(
            for: newWindow, among: ordered, opensInTabs: false) == nil)
        #expect(SessionWindowTabbing.preferredHostWindow(
            for: newWindow, among: ordered, opensInTabs: true) == frontSession)
    }

    @Test func probeConfiguresTabbingAndOnlyClosesWhenTheWindowCloses() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false)
        window.isReleasedWhenClosed = false

        var closed = 0
        let probe = SessionWindowProbeView()
        probe.opensInTabs = true
        probe.tabToolTip = "studio.local"
        probe.onClose = { closed += 1 }
        window.contentView?.addSubview(probe)

        #expect(window.tabbingIdentifier == SessionWindowTabbing.identifier)
        #expect(window.tabbingMode == .preferred)
        #expect(window.tab.toolTip == "studio.local")

        probe.opensInTabs = false
        probe.applyWindowSettings()
        #expect(window.tabbingMode == .automatic)

        // Ordering out (as happens when switching tabs) must not close the session.
        window.orderOut(nil)
        #expect(closed == 0)

        // Closing the window does.
        window.close()
        #expect(closed == 1)
    }
}
#endif
