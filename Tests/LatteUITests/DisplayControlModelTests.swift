import LatteCore
import Testing

@testable import LatteUI

@Suite("Display control model")
@MainActor
struct DisplayControlModelTests {
    @Test("A new sensor orientation must be read twice before the display rotates")
    func autoRotationDebounce() async {
        let controller = FakeDisplayController()
        let model = makeModel(controller: controller)
        model.autoRotateEnabled = true
        await controller.setSensor(.success(.portraitClockwise))

        await model.pollOrientation()
        #expect(await controller.rotations.isEmpty)

        await model.pollOrientation()
        #expect(await controller.rotations == [.portraitClockwise])
        #expect(model.activity == nil)
        #expect(!model.isWorking)
    }

    @Test("A landscape reading never flips a landscape display to 180°")
    func landscapeReadingsNeverFlip() async {
        let controller = FakeDisplayController()
        let model = makeModel(controller: controller)
        model.autoRotateEnabled = true
        await controller.setSensor(.success(.landscapeFlipped))

        for _ in 0..<3 {
            await model.pollOrientation()
        }
        #expect(await controller.rotations.isEmpty)
    }

    @Test("Only a run of three failed polls surfaces an error and disables auto-rotate")
    func pollFailureTolerance() async {
        let controller = FakeDisplayController()
        let model = makeModel(controller: controller)
        model.autoRotateEnabled = true
        model.autoRotateAvailable = true
        await controller.setSensor(.failure(FakeDisplayController.Failure()))

        await model.pollOrientation()
        await model.pollOrientation()
        #expect(model.autoRotateAvailable)
        #expect(model.errorMessage == nil)

        await model.pollOrientation()
        #expect(!model.autoRotateAvailable)
        #expect(model.errorMessage != nil)
    }

    @Test("Reopening the app shows a hidden item until the display next disconnects")
    func revealWhileDisconnected() async {
        let controller = FakeDisplayController()
        let model = makeModel(controller: controller)
        model.isConnected = false
        model.showOnlyWhenConnected = true
        #expect(!model.isMenuBarItemVisible)

        model.revealMenuBarItem()
        #expect(model.isMenuBarItemVisible)

        await model.refresh()
        #expect(model.isConnected && model.isMenuBarItemVisible)
        #expect(!model.isRevealedWhileDisconnected, "a connection spends the reveal")

        await controller.setRefreshError(DisplayControlError.noEspressoDisplay)
        await model.refresh()
        #expect(!model.isConnected)
        #expect(!model.isMenuBarItemVisible, "hidden again once the display has gone")
    }

    @Test("An unplugged display is a quiet state: no error text, the chosen icon, auto-rotate untouched")
    func absentDisplayIsNotAnError() async {
        let controller = FakeDisplayController()
        let model = makeModel(controller: controller)
        model.autoRotateEnabled = true
        model.autoRotateAvailable = true

        await controller.setRefreshError(DisplayControlError.noEspressoDisplay)
        await model.refresh()
        #expect(!model.isConnected)
        #expect(model.errorMessage == nil)
        #expect(model.statusText == "Not connected")
        #expect(model.statusSymbol == model.menuBarSymbol)

        // The orientation poll sees the same absence on its first try.
        model.isConnected = true
        await controller.setSensor(.failure(DisplayControlError.noEspressoDisplay))
        await model.pollOrientation()
        #expect(!model.isConnected)
        #expect(model.errorMessage == nil)
        #expect(model.autoRotateAvailable, "absence is not a sensor fault")

        // A failure with the display present is still an error.
        await controller.setRefreshError(FakeDisplayController.Failure())
        await model.refresh()
        #expect(model.errorMessage != nil)
        #expect(model.statusSymbol == .name("exclamationmark.triangle"))
    }

    @Test("Turning the setting on while disconnected keeps the item until the display next disconnects")
    func hidingWhileDisconnectedDoesNotVanish() async {
        let model = makeModel(controller: FakeDisplayController())
        model.isConnected = false
        model.setShowOnlyWhenConnected(true)
        #expect(model.isMenuBarItemVisible)
        #expect(model.isRevealedWhileDisconnected)

        model.setShowOnlyWhenConnected(false)
        #expect(model.isMenuBarItemVisible)
        #expect(!model.isRevealedWhileDisconnected)
    }

    @Test("A change in the number of screens schedules one refresh; the same count does not")
    func reconnectOnScreenChange() async {
        let controller = FakeDisplayController()
        let model = makeModel(controller: controller)

        model.reconnect.screensChanged(count: 3)
        await model.reconnect.task?.value
        #expect(await controller.refreshCount == 1)

        model.reconnect.screensChanged(count: 3)
        await model.reconnect.task?.value
        let refreshes = await controller.refreshCount
        #expect(refreshes == 1)
    }

    @Test("With only the Espresso online, an unreadable Mac backlight pauses matching quietly")
    func matchingPausesWithoutMacDisplay() async {
        let controller = FakeDisplayController()
        let mac = FakeMacBrightness()
        let model = makeModel(controller: controller, macBrightness: mac)
        model.brightnessFollower.isEnabled = true
        model.brightnessFollower.macDisplayPresent = { false }

        mac.fails = true
        await model.brightnessFollower.tick()
        #expect(!model.brightnessFollower.macDisplayAvailable)
        #expect(!model.brightnessFollower.isActive)
        #expect(model.brightnessFollower.problem == nil)
        #expect(await controller.brightnessWrites.isEmpty)

        // Manual control is back meanwhile.
        model.brightness = 40
        await model.commitBrightness()
        #expect(await controller.brightnessWrites == [40])

        mac.fails = false
        mac.value = 0.62
        await model.brightnessFollower.tick()
        #expect(model.brightnessFollower.macDisplayAvailable)
        #expect(model.brightnessFollower.isActive)
    }

    @Test("With another display online, an unreadable Mac backlight is a fault")
    func matchingReportsFaultWithMacDisplay() async {
        let mac = FakeMacBrightness()
        let model = makeModel(controller: FakeDisplayController(), macBrightness: mac)
        model.brightnessFollower.isEnabled = true
        model.brightnessFollower.macDisplayPresent = { true }

        mac.fails = true
        await model.brightnessFollower.tick()
        #expect(model.brightnessFollower.macDisplayAvailable)
        #expect(model.brightnessFollower.problem?.hasPrefix("Can't read the Mac display's brightness.") == true)
    }

    @Test("Arrangement needing another display is a quiet note; a failed arrangement is an error")
    func arrangementNoteVersusError() async {
        let controller = FakeDisplayController()
        let model = makeModel(controller: controller)

        await controller.setArrangementError(DisplayControlError.unsupportedActiveDisplayCount(1))
        await model.refresh()
        #expect(!model.arrangementAvailable)
        #expect(model.arrangementNote == "Arrangement needs another display.")
        #expect(model.arrangementErrorMessage == nil)

        await controller.setArrangementError(DisplayControlError.displayConfigurationFailed(1_002))
        await model.refresh()
        #expect(model.arrangementAvailable)
        #expect(model.arrangementNote == nil)
        #expect(model.arrangementErrorMessage != nil)

        await controller.setArrangementError(nil)
        await model.refresh()
        #expect(model.arrangementNote == nil && model.arrangementErrorMessage == nil)
    }

    @Test("Matching writes the Espresso only when the mapped target changes, pinned outside the range")
    func matchingWritesOnChange() async {
        let controller = FakeDisplayController()
        let mac = FakeMacBrightness()
        let model = makeModel(controller: controller, macBrightness: mac)
        model.brightnessFollower.range = BrightnessRange(macMinPercent: 30, macMaxPercent: 90)
        model.brightnessFollower.isEnabled = true

        mac.value = 0.62
        await model.brightnessFollower.tick()
        await model.brightnessFollower.tick()
        #expect(await controller.brightnessWrites == [53])
        #expect(model.brightnessFollower.matchedMacPercent == 62)

        mac.value = 0.63
        await model.brightnessFollower.tick()
        #expect(await controller.brightnessWrites == [53, 55])

        mac.value = 0.20
        await model.brightnessFollower.tick()
        mac.value = 0.25
        await model.brightnessFollower.tick()
        #expect(await controller.brightnessWrites == [53, 55, 0])
    }

    @Test("The range lock brings the Mac back only after its reading has settled")
    func rangeLockSettles() async {
        let controller = FakeDisplayController()
        let mac = FakeMacBrightness()
        let model = makeModel(controller: controller, macBrightness: mac)
        model.brightnessFollower.range = BrightnessRange(macMinPercent: 30, macMaxPercent: 90)
        model.brightnessFollower.isEnabled = true
        model.brightnessFollower.clampsMacToRange = true

        mac.value = 0.20
        await model.brightnessFollower.tick()
        #expect(mac.writes.isEmpty)
        await model.brightnessFollower.tick()
        #expect(mac.writes == [0.30])
    }
}
