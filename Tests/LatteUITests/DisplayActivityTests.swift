import LatteCore
import Testing

@testable import LatteUI

@Suite("Display activity status")
struct DisplayActivityTests {
    @Test("Only brightness hides the spinner, and lengthy changes name their target")
    func statusAndIndicator() {
        #expect(DisplayActivity.brightness.statusText == nil)
        #expect(!DisplayActivity.brightness.showsIndicator)
        #expect(DisplayActivity.refreshing.showsIndicator)
        #expect(DisplayActivity.autoRotating(.portraitClockwise).statusText == "Auto-rotating to Portrait 90°")
        #expect(
            DisplayActivity.rotating(.landscape, arranges: true).statusText == "Rotating and arranging to Landscape")
        #expect(DisplayActivity.rotating(.landscape, arranges: false).statusText == "Rotating to Landscape")
        #expect(DisplayActivity.arranging(.centered(.left)).statusText == "Changing arrangement to Left")
        #expect(
            DisplayActivity.arranging(DisplayPlacement(side: .left, offset: 0.2)).statusText == "Moving the display")
    }
}
