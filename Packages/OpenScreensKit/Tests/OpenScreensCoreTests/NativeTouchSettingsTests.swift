import Foundation
import Testing
@testable import OpenScreensCore

@Suite struct NativeTouchSettingsTests {
    @Test func nativeTouchDefaultsOnWithoutChangingTheInputMode() {
        let settings = ConnectionSettings.defaults(for: .mac)
        #expect(settings.usesNativeTouch)
        #expect(settings.touchInput == .trackpad)
    }

    @Test func missingPreferenceDefaultsOnAndExplicitChoicesPersist() throws {
        for mode in ["trackpad", "touch"] {
            let data = Data("{\"touchInput\":\"\(mode)\"}".utf8)
            var saved = try JSONDecoder().decode(ConnectionSettings.self, from: data)
            #expect(saved.touchInput.rawValue == mode)
            #expect(saved.usesNativeTouch)
            let encoded = try JSONEncoder().encode(saved)
            let object = try JSONSerialization.jsonObject(with: encoded) as? [String: Any]
            #expect(object?["nativeTouch"] == nil)
            for enabled in [false, true] {
                saved.usesNativeTouch = enabled
                saved = try JSONDecoder().decode(ConnectionSettings.self, from: JSONEncoder().encode(saved))
                #expect(saved.usesNativeTouch == enabled)
                #expect(saved.touchInput.rawValue == mode)
            }
        }
    }
}
