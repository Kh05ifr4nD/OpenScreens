#if os(macOS)
import AppKit
import SwiftUI

/// Native macOS window tabbing for session windows.
///
/// Session windows share one tabbing identifier so AppKit's Window menu
/// (Show Tab Bar, Merge All Windows, dragging tabs together and apart) acts
/// on sessions without pulling the library or file browser windows into the
/// same tab group.
enum SessionWindowTabbing {
    static let identifier = NSWindow.TabbingIdentifier("com.burakgon.openscreens.session")

    struct CandidateWindow: Equatable {
        let id: ObjectIdentifier
        let tabbingIdentifier: NSWindow.TabbingIdentifier
        let isVisible: Bool
        let isMiniaturized: Bool
    }

    static func tabbingMode(opensInTabs: Bool) -> NSWindow.TabbingMode {
        opensInTabs ? .preferred : .automatic
    }

    /// The frontmost visible session window to attach a newly opened session
    /// window to when opening sessions in tabs is turned on.
    ///
    /// A new session is usually opened from the library or the menu bar, when
    /// no session window is key. AppKit's automatic tabbing only groups with
    /// the current key window, so we look for an existing session window
    /// ourselves.
    static func preferredHostWindow(
        for windowID: ObjectIdentifier,
        among orderedWindows: [CandidateWindow],
        opensInTabs: Bool
    ) -> ObjectIdentifier? {
        guard opensInTabs else { return nil }
        return orderedWindows.first { candidate in
            candidate.id != windowID
                && candidate.tabbingIdentifier == identifier
                && candidate.isVisible
                && !candidate.isMiniaturized
        }?.id
    }

    static func preferredHostWindow(for window: NSWindow, opensInTabs: Bool) -> NSWindow? {
        let ordered = NSApp.orderedWindows
        let candidates = ordered.map {
            CandidateWindow(
                id: ObjectIdentifier($0),
                tabbingIdentifier: $0.tabbingIdentifier,
                isVisible: $0.isVisible,
                isMiniaturized: $0.isMiniaturized)
        }
        guard let targetID = preferredHostWindow(
            for: ObjectIdentifier(window), among: candidates, opensInTabs: opensInTabs)
        else { return nil }
        return ordered.first { ObjectIdentifier($0) == targetID }
    }
}

extension View {
    /// Configures a session window for macOS window tabbing and reports when
    /// the window itself is closed (never when another tab is selected).
    func sessionWindowTabbing(
        opensInTabs: Bool,
        tabToolTip: String,
        onClose: @escaping () -> Void
    ) -> some View {
        background(SessionWindowAccessor(
            opensInTabs: opensInTabs,
            tabToolTip: tabToolTip,
            onClose: onClose))
    }

    /// Keeps a non-session window (the library or a file browser) out of
    /// Window > Merge All Windows and tab groups.
    func disallowsWindowTabbing() -> some View {
        background(DisallowWindowTabbingAccessor())
    }
}

private struct SessionWindowAccessor: NSViewRepresentable {
    let opensInTabs: Bool
    let tabToolTip: String
    let onClose: () -> Void

    func makeNSView(context: Context) -> SessionWindowProbeView {
        let view = SessionWindowProbeView()
        view.opensInTabs = opensInTabs
        view.tabToolTip = tabToolTip
        view.onClose = onClose
        return view
    }

    func updateNSView(_ view: SessionWindowProbeView, context: Context) {
        view.opensInTabs = opensInTabs
        view.tabToolTip = tabToolTip
        view.onClose = onClose
        view.applyWindowSettings()
    }
}

final class SessionWindowProbeView: NSView {
    var opensInTabs = false
    var tabToolTip = ""
    var onClose: (() -> Void)?

    private weak var observedWindow: NSWindow?
    private var didAttemptInitialTabbing = false

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window !== observedWindow else {
            applyWindowSettings()
            return
        }
        NotificationCenter.default.removeObserver(self)
        observedWindow = window
        guard let window else { return }

        NSWindow.allowsAutomaticWindowTabbing = true
        window.tabbingIdentifier = SessionWindowTabbing.identifier
        applyWindowSettings()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowWillClose(_:)),
            name: NSWindow.willCloseNotification,
            object: window)

        if !didAttemptInitialTabbing {
            didAttemptInitialTabbing = true
            let shouldTab = opensInTabs
            // Let SwiftUI finish presenting the new window before attaching it
            // to an existing session window's tab group.
            DispatchQueue.main.async { [weak self, weak window] in
                guard let self, let window, window === self.window, shouldTab else { return }
                guard (window.tabbedWindows?.count ?? 0) <= 1,
                      let host = SessionWindowTabbing.preferredHostWindow(for: window, opensInTabs: true)
                else { return }
                host.addTabbedWindow(window, ordered: .above)
                window.makeKeyAndOrderFront(nil)
            }
        }
    }

    func applyWindowSettings() {
        guard let window else { return }
        window.tabbingMode = SessionWindowTabbing.tabbingMode(opensInTabs: opensInTabs)
        window.tab.toolTip = tabToolTip
    }

    @objc private func windowWillClose(_ notification: Notification) {
        onClose?()
    }
}

private struct DisallowWindowTabbingAccessor: NSViewRepresentable {
    func makeNSView(context: Context) -> DisallowWindowTabbingView {
        DisallowWindowTabbingView()
    }

    func updateNSView(_ view: DisallowWindowTabbingView, context: Context) {
        view.window?.tabbingMode = .disallowed
    }
}

private final class DisallowWindowTabbingView: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.tabbingMode = .disallowed
    }
}
#endif
