import AppKit
import SwiftUI

/// The "Espresso brightness keys" block in Settings: an on/off switch, the two
/// recorders, and the Accessibility prompt when access is missing.
struct ShortcutSettingsView: View {
    @Bindable var model: DisplayControlModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SettingRow(
                title: Text("Match \(Image(systemName: "apple.logo")) brightness"),
                description: model.brightnessFollower.macDisplayAvailable
                    ? "Espresso follows the Mac's brightness." : "No display found",
                isOn: matchMain
            )
            .accessibilityLabel("Match Mac brightness")
            .disabled(model.shortcuts.isEnabled || !model.brightnessFollower.macDisplayAvailable)

            if model.brightnessFollower.isActive {
                Button(action: beginCalibration) {
                    HStack {
                        Text("Calibrate display…")
                        Spacer()
                    }
                }
                .buttonStyle(.menuRow)
                .disabled(!model.isConnected)
                .help("Match the Mac to the Espresso by eye at its brightest and its dimmest.")
                // The same edges as the Refresh and Quit rows, so the hover
                // highlight lines up and the label sits with the titles.
                .padding(.horizontal, -MenuTheme.Metrics.rowHorizontalPadding)
            }

            SettingRow(title: "Brightness hotkeys", isOn: enabled)
                .disabled(model.brightnessFollower.isActive)

            if model.shortcuts.isEnabled, !model.brightnessFollower.isActive {
                ShortcutRecorderField(
                    title: "Brighter",
                    shortcut: model.shortcuts.brightnessUp,
                    onChange: { model.shortcuts.setBrightnessUp($0) },
                    onRecordingChanged: { model.shortcuts.setRecording($0) }
                )
                ShortcutRecorderField(
                    title: "Dimmer",
                    shortcut: model.shortcuts.brightnessDown,
                    onChange: { model.shortcuts.setBrightnessDown($0) },
                    onRecordingChanged: { model.shortcuts.setRecording($0) }
                )

                if let problem = model.shortcuts.problem {
                    Text(problem)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Button("Open Accessibility Settings", action: openAccessibilitySettings)
                    }
                    .controlSize(.small)
                }
            }
        }
    }

    private var matchMain: Binding<Bool> {
        Binding(
            // Shows off while there is no Mac display to follow; the stored
            // choice is kept and the switch comes back on when one returns.
            get: { model.brightnessFollower.isActive },
            set: { model.setMatchMainBrightness($0) }
        )
    }

    private var enabled: Binding<Bool> {
        Binding(
            get: { model.shortcuts.isEnabled },
            set: { model.setGlobalShortcutsEnabled($0) }
        )
    }

    private func beginCalibration() {
        Task { await model.brightnessFollower.beginCalibration() }
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

#Preview {
    ShortcutSettingsView(model: .preview(.settings))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}
