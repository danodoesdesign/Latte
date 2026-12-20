import LatteCore
import SwiftUI

/// Calibrate display: the menu body while the Espresso is pinned at its
/// brightest, then its dimmest, and the user matches the Mac to it by eye.
/// Two saves set the checkpoints; the normal menu returns on its own.
struct BrightnessCalibrationView: View {
    @Bindable var model: DisplayControlModel

    @State private var macValue: Double = 50
    @State private var isEditingMac = false

    private var follower: BrightnessFollower {
        model.brightnessFollower
    }

    var body: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 10) {
                switch follower.calibration {
                case .maximum:
                    header("Match the maximum", step: "1 of 2")
                    instruction(
                        "The Espresso is at its brightest. Adjust the Mac's brightness until the two displays look the same, then save."
                    )
                    macSlider
                    buttons
                case .minimum:
                    header("Match the minimum", step: "2 of 2")
                    note("Maximum brightness saved.")
                    instruction(
                        "The Espresso is at its dimmest. Adjust the Mac again until the two look the same, then save."
                    )
                    macSlider
                    if let problem = follower.calibrationProblem {
                        note(problem)
                    }
                    buttons
                case .done:
                    header("Calibrated", step: nil)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.accentColor)
                            .accessibilityHidden(true)
                        instruction(
                            "Minimum brightness saved. The Espresso now follows the Mac between \(Int(follower.range.macMinPercent))% and \(Int(follower.range.macMaxPercent))%."
                        )
                    }
                case nil:
                    EmptyView()
                }
            }
        }
        .animation(MenuTheme.Motion.quick, value: follower.calibration)
        .onAppear(perform: syncMac)
        .onChange(of: follower.mainBrightnessPercent) { _, newValue in
            if !isEditingMac, let newValue {
                macValue = Double(newValue)
            }
        }
        // A stale confirmation must not greet the next open.
        .onDisappear { follower.finishCalibration() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityTitle)
    }

    private var accessibilityTitle: String {
        switch follower.calibration {
        case .maximum: "Calibrate display, step 1 of 2"
        case .minimum: "Calibrate display, step 2 of 2"
        case .done: "Display calibrated"
        case nil: "Calibrate display"
        }
    }

    private func header(_ title: String, step: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .bold()
            Spacer()
            if let step {
                Text(step)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func instruction(_ text: String) -> some View {
        Text(text)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The Mac's own slider, as in the match editor but without the notches
    /// or the lock: the user takes the Mac wherever the match is.
    private var macSlider: some View {
        HStack(spacing: MenuTheme.Bar.spacing) {
            BarIcon(systemImage: "apple.logo")
                .accessibilityHidden(true)
            Slider(value: $macValue, in: 0...100, onEditingChanged: macEditingChanged)
                .controlSize(.large)
                .frame(height: MenuTheme.Bar.rowHeight)
                .accessibilityLabel("Mac display brightness")
                .accessibilityValue("\(Int(macValue.rounded()))%")
                .onChange(of: macValue) { _, newValue in
                    if isEditingMac {
                        follower.setMainBrightness(percent: newValue)
                    }
                }
        }
    }

    private var buttons: some View {
        HStack {
            Button("Cancel") { follower.cancelCalibration() }
            Spacer()
            Button("Save") { Task { await follower.saveCalibrationStep() } }
                .keyboardShortcut(.defaultAction)
                .disabled(follower.calibrationWriteInFlight)
        }
        .controlSize(.small)
    }

    private func syncMac() {
        if let percent = follower.mainBrightnessPercent {
            macValue = Double(percent)
        }
    }

    private func macEditingChanged(_ isEditing: Bool) {
        isEditingMac = isEditing
        if !isEditing {
            follower.setMainBrightness(percent: macValue)
            if let percent = follower.mainBrightnessPercent {
                macValue = Double(percent)
            }
        }
    }
}

#Preview("Maximum") {
    BrightnessCalibrationView(model: .preview(.calibratingMaximum))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}

#Preview("Minimum, too bright") {
    BrightnessCalibrationView(model: .preview(.calibratingMinimumTooBright))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}

#Preview("Calibrated") {
    BrightnessCalibrationView(model: .preview(.calibrated))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}
