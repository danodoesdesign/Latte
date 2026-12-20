import LatteCore
import SwiftUI

/// Replaces the Espresso slider while Match Apple brightness is on.
///
/// Simple view: the Mac's slider with the Espresso's two checkpoints as
/// draggable notches inside its track, and the range lock on the right.
/// Advanced view (click the Apple mark): adds the Espresso's own range bar
/// underneath, tied to the notches with faint dashed lines.
struct BrightnessMatchEditor: View {
    @Bindable var model: DisplayControlModel

    @State private var macValue: Double = 50
    @State private var isEditingMac = false
    @State private var range: BrightnessRange = .full

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: MenuTheme.Bar.rowSpacing) {
                HStack(spacing: MenuTheme.Bar.spacing) {
                    BarIconButton(
                        systemImage: "apple.logo",
                        tint: model.brightnessFollower.showsAdvancedEditor ? Color.accentColor : Color.secondary,
                        action: toggleAdvanced
                    )
                    .help(
                        model.brightnessFollower.showsAdvancedEditor
                            ? "Switch to the simple view"
                            : "Switch to the advanced view, which shows the Espresso's own bar"
                    )
                    .accessibilityLabel("Brightness view")
                    .accessibilityValue(model.brightnessFollower.showsAdvancedEditor ? "Advanced" : "Simple")

                    Slider(value: $macValue, in: 0...100, onEditingChanged: macEditingChanged)
                        .controlSize(.large)
                        .frame(height: MenuTheme.Bar.rowHeight)
                        .accessibilityLabel("Mac display brightness")
                        .accessibilityValue("\(Int(macValue.rounded()))%")
                        .onChange(of: macValue) { _, newValue in
                            if isEditingMac {
                                model.brightnessFollower.setMainBrightness(percent: newValue)
                            }
                        }
                        .overlay {
                            RangeStopsOverlay(
                                range: $range,
                                macPercent: macValue,
                                isLocked: model.brightnessFollower.clampsMacToRange
                            ) {
                                model.brightnessFollower.setRange(range)
                            }
                        }

                    BarIconButton(
                        systemImage: model.brightnessFollower.clampsMacToRange ? "lock.fill" : "lock.open",
                        tint: model.brightnessFollower.clampsMacToRange ? Color.accentColor : Color.secondary,
                        action: toggleLock
                    )
                    .help(
                        "Range lock: keep the Mac's own brightness between the Espresso's checkpoints, so its brightness keys stop where the Espresso stops."
                    )
                    .accessibilityLabel("Range lock")
                    .accessibilityValue(model.brightnessFollower.clampsMacToRange ? "On" : "Off")
                }

                if model.brightnessFollower.showsAdvancedEditor {
                    HStack(spacing: MenuTheme.Bar.spacing) {
                        BarIcon(systemImage: "cup.and.saucer.fill")
                            .accessibilityHidden(true)
                        BrightnessRangeBar(range: $range, macPercent: model.brightnessFollower.matchedMacPercent) {
                            model.brightnessFollower.setRange(range)
                        }
                        BarIconButton(
                            systemImage: "arrow.counterclockwise",
                            tint: model.brightnessFollower.rangeIsCustom ? Color.accentColor : Color.secondary,
                            action: model.brightnessFollower.resetRange
                        )
                        .help("Reset the Espresso's range to the profile default")
                        .accessibilityLabel("Reset range")
                    }
                    .transition(.scale(scale: 0.6, anchor: .top).combined(with: .opacity))
                }
            }
            .background {
                if model.brightnessFollower.showsAdvancedEditor {
                    BrightnessConnectors(range: range)
                        .transition(.opacity)
                }
            }
            .animation(MenuTheme.Motion.reveal, value: model.brightnessFollower.showsAdvancedEditor)

            if let problem = model.brightnessFollower.problem {
                Text(problem)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }
        }
        .onAppear(perform: sync)
        .onChange(of: model.brightnessFollower.range) { _, newValue in range = newValue }
        .onChange(of: model.brightnessFollower.mainBrightnessPercent) { _, newValue in
            if !isEditingMac, let newValue { macValue = Double(newValue) }
        }
    }

    /// Animated as a whole-menu layout change, like opening a tray, so
    /// everything below slides down rather than jumping.
    private func toggleAdvanced() {
        withAnimation(MenuTheme.Motion.reveal) {
            model.brightnessFollower.setShowsAdvancedEditor(!model.brightnessFollower.showsAdvancedEditor)
        }
    }

    private func toggleLock() {
        model.setClampMainBrightnessToRange(!model.brightnessFollower.clampsMacToRange)
    }

    private func sync() {
        range = model.brightnessFollower.range
        if let percent = model.brightnessFollower.mainBrightnessPercent {
            macValue = Double(percent)
        }
    }

    private func macEditingChanged(_ isEditing: Bool) {
        isEditingMac = isEditing
        if !isEditing {
            model.brightnessFollower.setMainBrightness(percent: macValue)
            if let percent = model.brightnessFollower.mainBrightnessPercent {
                macValue = Double(percent)
            }
        }
    }
}

#Preview("Simple") {
    BrightnessMatchEditor(model: .preview(.matching))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}

#Preview("Advanced, locked") {
    BrightnessMatchEditor(model: .preview(.matchingLocked))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}
