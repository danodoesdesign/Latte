import CoreGraphics
import Testing

@testable import LatteCore

@Suite("Mac backlit display")
struct MacBacklitDisplayTests {
    @Test("The backlit display is the built-in panel when online, otherwise the main display")
    func choosesBuiltInFirst() {
        let online = MacBacklitDisplay.onlineDisplayIDs()
        let chosen = MacBacklitDisplay.displayID()
        #expect(online.contains(chosen) || online.isEmpty)
        if MacBacklitDisplay.builtInIsOnline() {
            #expect(CGDisplayIsBuiltin(chosen) != 0)
        } else {
            #expect(chosen == CGMainDisplayID())
        }
    }
}
