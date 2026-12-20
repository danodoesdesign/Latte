import SwiftUI

/// The brightness slider as the system Display menu draws it: a small sun on
/// the left, a large sun on the right, no label or percentage. The suns are
/// buttons that step brightness by a tenth of the range per click.
struct BrightnessControlView: View {
    @Bindable var model: DisplayControlModel

    var body: some View {
        if model.brightnessFollower.isActive {
            BrightnessMatchEditor(model: model)
                .disabled(!model.isConnected)
                // The notches and range handles are gestures, not controls, so
                // take them out of hit testing as well as disabling them.
                .allowsHitTesting(model.isConnected)
                .opacity(model.isConnected ? 1 : 0.45)
                .animation(MenuTheme.Motion.quick, value: model.isConnected)
        } else {
            sliderRow
        }
    }

    private var sliderRow: some View {
        HStack(spacing: MenuTheme.Bar.spacing) {
            BarIconButton(systemImage: "sun.min", action: { step(-1) })
                .accessibilityLabel("Decrease brightness")
                .help("Decrease brightness by 10%. Right-click for presets.")
                .contextMenu { presetMenu }

            Slider(
                value: brightnessValue,
                in: 0...model.maximumBrightness,
                onEditingChanged: brightnessEditingChanged
            )
            .controlSize(.large)
            .frame(height: MenuTheme.Bar.rowHeight)
            .accessibilityLabel("Brightness")
            .accessibilityValue(
                Text(brightnessPercent, format: .percent.precision(.fractionLength(0)))
            )

            BarIconButton(systemImage: "sun.max", action: { step(1) })
                .accessibilityLabel("Increase brightness")
                .help("Increase brightness by 10%. Right-click for presets.")
                .contextMenu { presetMenu }
        }
        .disabled(!model.isConnected || model.brightnessFollower.isActive)
        // With nothing connected the row stays but recedes, as Popover's
        // waveform does, rather than showing a bright knob for no display.
        .opacity(model.isConnected ? 1 : 0.45)
        .animation(MenuTheme.Motion.quick, value: model.isConnected)
    }

    /// Right-click presets, checked when the display is within a step of one.
    @ViewBuilder
    private var presetMenu: some View {
        ForEach(BrightnessPreset.allCases) { preset in
            Toggle(isOn: isAtPreset(preset)) {
                Label(preset.title, systemImage: preset.systemImage)
            }
        }
    }

    private func isAtPreset(_ preset: BrightnessPreset) -> Binding<Bool> {
        Binding(
            get: { abs(brightnessPercent - preset.fraction) < 0.03 },
            set: { _ in model.setBrightness(fraction: preset.fraction) }
        )
    }

    /// Keeps the model on whole DDC steps without the tick marks a stepped
    /// slider draws on macOS.
    private var brightnessValue: Binding<Double> {
        Binding(
            get: { model.brightness },
            set: { model.brightness = $0.rounded() }
        )
    }

    private var brightnessPercent: Double {
        model.brightness / model.maximumBrightness
    }

    private func brightnessEditingChanged(_ isEditing: Bool) {
        guard !isEditing else { return }
        Task {
            await model.commitBrightness()
        }
    }

    private func step(_ direction: Double) {
        model.nudgeBrightness(direction)
    }
}

#Preview("Slider") {
    BrightnessControlView(model: .preview(.connected))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}

#Preview("Matching") {
    BrightnessControlView(model: .preview(.matchingLocked))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}
