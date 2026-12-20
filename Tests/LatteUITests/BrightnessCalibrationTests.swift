import Foundation
import LatteCore
import Testing

@testable import LatteUI

@Suite("Brightness calibration")
@MainActor
struct BrightnessCalibrationTests {
    /// Match on, the Mac at 50%, the pair on a 30–90 range.
    private func makeMatchingModel(
        controller: FakeDisplayController, mac: FakeMacBrightness, defaults: UserDefaults? = nil
    ) -> DisplayControlModel {
        let model = makeModel(controller: controller, macBrightness: mac, defaults: defaults)
        model.brightnessFollower.isEnabled = true
        model.brightnessFollower.range = BrightnessRange(macMinPercent: 30, macMaxPercent: 90)
        mac.value = 0.5
        return model
    }

    @Test("Starting calibration pins the Espresso at its brightest and matching stands aside")
    func beginPinsMaximum() async {
        let controller = FakeDisplayController()
        let mac = FakeMacBrightness()
        let model = makeMatchingModel(controller: controller, mac: mac)
        let follower = model.brightnessFollower
        defer { withExtendedLifetime(model) {} }

        await follower.beginCalibration()
        #expect(follower.calibration == .maximum)
        #expect(await controller.brightnessWrites == [100])

        mac.value = 0.9
        await follower.tick()
        await follower.tick()
        #expect(await controller.brightnessWrites == [100], "no matching writes while calibrating")
        #expect(follower.mainBrightnessPercent == 90, "the reading stays live for the slider")

        follower.clampsMacToRange = true
        follower.setMainBrightness(percent: 100)
        #expect(mac.writes.last == 1.0, "the range lock does not clamp while calibrating")
        #expect(!follower.shouldSwallowPlainBrightnessKey(KeyboardShortcutSpec.brightnessUpMediaKey))
    }

    @Test("Saving the maximum reads the Mac itself and pins the Espresso at its dimmest")
    func saveMaximum() async {
        let controller = FakeDisplayController()
        let mac = FakeMacBrightness()
        let model = makeMatchingModel(controller: controller, mac: mac)
        let follower = model.brightnessFollower
        defer { withExtendedLifetime(model) {} }

        await follower.beginCalibration()
        mac.value = 0.91
        await follower.saveCalibrationStep()
        #expect(follower.calibration == .minimum)
        #expect(await controller.brightnessWrites == [100, 0])
    }

    @Test("Saving the minimum stores the pair's range, restores the Mac, and resumes matching")
    func saveMinimum() async {
        let controller = FakeDisplayController()
        let mac = FakeMacBrightness()
        let model = makeMatchingModel(controller: controller, mac: mac)
        let follower = model.brightnessFollower
        defer { withExtendedLifetime(model) {} }

        await follower.beginCalibration()
        mac.value = 0.91
        await follower.saveCalibrationStep()
        mac.value = 0.28
        await follower.saveCalibrationStep()
        #expect(follower.range == BrightnessRange(macMinPercent: 28, macMaxPercent: 91))
        #expect(follower.rangeIsCustom)
        #expect(follower.calibration == nil, "the confirmation is over at once with an immediate clock")
        #expect(mac.writes.last == 0.5, "the Mac goes back to where it was")

        await follower.tick()
        // 50% of the Mac on a 28…91 range is 22/63 of the Espresso.
        #expect(await controller.brightnessWrites == [100, 0, 35])
    }

    @Test("A minimum not below the maximum is refused quietly and can be retried")
    func minimumTooBright() async {
        let controller = FakeDisplayController()
        let mac = FakeMacBrightness()
        let model = makeMatchingModel(controller: controller, mac: mac)
        let follower = model.brightnessFollower
        defer { withExtendedLifetime(model) {} }

        await follower.beginCalibration()
        mac.value = 0.91
        await follower.saveCalibrationStep()
        mac.value = 0.89
        await follower.saveCalibrationStep()
        #expect(follower.calibration == .minimum)
        #expect(follower.calibrationProblem != nil)
        #expect(follower.range == BrightnessRange(macMinPercent: 30, macMaxPercent: 90))
        #expect(!follower.rangeIsCustom)

        mac.value = 0.3
        await follower.saveCalibrationStep()
        #expect(follower.calibration == nil)
        #expect(follower.calibrationProblem == nil)
        #expect(follower.range == BrightnessRange(macMinPercent: 30, macMaxPercent: 91))
    }

    @Test("Cancelling restores the Mac and matching without saving")
    func cancelRestores() async {
        let controller = FakeDisplayController()
        let mac = FakeMacBrightness()
        let model = makeMatchingModel(controller: controller, mac: mac)
        let follower = model.brightnessFollower
        defer { withExtendedLifetime(model) {} }

        await follower.beginCalibration()
        mac.value = 0.9
        follower.cancelCalibration()
        #expect(follower.calibration == nil)
        #expect(!follower.rangeIsCustom)
        #expect(mac.writes.last == 0.5)

        await follower.tick()
        // 50% on 30…90 is a third of the Espresso.
        #expect(await controller.brightnessWrites == [100, 33])
    }

    @Test("The display disconnecting, Match turning off, or the Mac display going away cancels calibration")
    func interruptionsCancel() async {
        let controller = FakeDisplayController()
        let mac = FakeMacBrightness()
        let model = makeMatchingModel(controller: controller, mac: mac)
        await model.brightnessFollower.beginCalibration()
        await controller.setRefreshError(DisplayControlError.noEspressoDisplay)
        await model.refresh()
        #expect(model.brightnessFollower.calibration == nil)

        let second = makeMatchingModel(controller: FakeDisplayController(), mac: FakeMacBrightness())
        await second.brightnessFollower.beginCalibration()
        second.brightnessFollower.setEnabled(false)
        #expect(second.brightnessFollower.calibration == nil)
        #expect(!second.brightnessFollower.isEnabled)

        let thirdMac = FakeMacBrightness()
        let thirdModel = makeMatchingModel(controller: FakeDisplayController(), mac: thirdMac)
        let third = thirdModel.brightnessFollower
        defer { withExtendedLifetime(thirdModel) {} }
        await third.beginCalibration()
        third.macDisplayPresent = { false }
        thirdMac.fails = true
        await third.tick()
        #expect(third.calibration == nil)
        #expect(!third.macDisplayAvailable)
    }

    @Test("A calibration survives a relaunch")
    func calibrationPersists() async {
        let defaults = makeTestDefaults()
        let controller = FakeDisplayController()
        let mac = FakeMacBrightness()
        let model = makeMatchingModel(controller: controller, mac: mac, defaults: defaults)
        // The pair key exists only once a display has been seen.
        await model.refresh()
        mac.value = 0.5
        await model.brightnessFollower.beginCalibration()
        mac.value = 0.91
        await model.brightnessFollower.saveCalibrationStep()
        mac.value = 0.28
        await model.brightnessFollower.saveCalibrationStep()

        let relaunched = makeModel(controller: FakeDisplayController(), defaults: defaults)
        await relaunched.refresh()
        #expect(relaunched.brightnessFollower.range == BrightnessRange(macMinPercent: 28, macMaxPercent: 91))
        #expect(relaunched.brightnessFollower.rangeIsCustom)
    }
}
