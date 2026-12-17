import CoreGraphics
import OpenScreensCore
import Testing
import rootshellVNC
@testable import OpenScreensUI

struct NativeTouchTests {
    private let display = VNCRemoteDisplay(id: 17, frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))

    @Test func nativeReportsRequireTouchOnASupportedMacWithThePreferenceEnabled() {
        var settings = ConnectionSettings()
        settings.displays = .single
        settings.touchInput = .touch
        settings.usesNativeTouch = false
        #expect(RemoteSession.nativeTouchTarget(
            kind: .mac, settings: settings, canSendInput: true, supportsHID: true, displays: [display]) == nil)
        settings.usesNativeTouch = true
        for kind in ComputerKind.allCases {
            for mode in TouchInputMode.allCases {
                settings.touchInput = mode
                let target = RemoteSession.nativeTouchTarget(
                    kind: kind, settings: settings, canSendInput: true, supportsHID: true, displays: [display])
                #expect(target == (kind == .mac && mode == .touch ? display.id : nil))
            }
        }
    }

    @Test func unsupportedSessionsFallBackToOrdinaryTouch() {
        var settings = ConnectionSettings.defaults(for: .mac)
        settings.displays = .single
        settings.touchInput = .touch
        func target(input: Bool = true, hid: Bool = true, displays: [VNCRemoteDisplay]) -> UInt32? {
            RemoteSession.nativeTouchTarget(
                kind: .mac, settings: settings, canSendInput: input, supportsHID: hid, displays: displays)
        }
        #expect(target(displays: [display]) == display.id)
        #expect(target(input: false, displays: [display]) == nil)
        #expect(target(hid: false, displays: [display]) == nil)
        #expect(target(displays: [display]) == display.id)
        #expect(target(displays: []) == nil)
        #expect(target(displays: [display, VNCRemoteDisplay(id: 18, frame: display.frame)]) == nil)
        for layout in [DisplayLayout.twoVirtual, .allCombined] {
            settings.displays = layout
            #expect(target(displays: [display]) == nil)
        }
    }
}
