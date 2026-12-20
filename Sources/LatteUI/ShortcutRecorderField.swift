import AppKit
import SwiftUI

/// Shows a shortcut and records a new one on click: the next key combination
/// pressed while the menu is open, including the brightness keys, becomes the
/// shortcut. Esc cancels.
struct ShortcutRecorderField: View {
    let title: String
    let shortcut: KeyboardShortcutSpec
    let onChange: (KeyboardShortcutSpec) -> Void
    /// Lets the global monitor stand aside while keys are being recorded.
    var onRecordingChanged: (Bool) -> Void = { _ in }

    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        HStack {
            Text(title)
            Spacer(minLength: 8)
            Button(action: toggleRecording) {
                Text(isRecording ? "Press keys…" : shortcut.displayString)
                    .font(.callout)
                    .foregroundStyle(isRecording ? Color.accentColor : Color(nsColor: .labelColor))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 5)
                            .fill(MenuTheme.Palette.label(0.08))
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 5)
                            .strokeBorder(isRecording ? Color.accentColor : Color.clear, lineWidth: 1)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityValue(isRecording ? "Recording" : shortcut.displayString)
            .accessibilityHint("Click, then press the new shortcut")
        }
        .onDisappear(perform: stopRecording)
    }

    private func toggleRecording() {
        isRecording ? stopRecording() : startRecording()
    }

    private func startRecording() {
        isRecording = true
        onRecordingChanged(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .systemDefined]) { event in
            if event.type == .keyDown, event.keyCode == 53 {  // Esc
                MainActor.assumeIsolated { stopRecording() }
                return nil
            }
            guard let spec = KeyboardShortcutSpec.from(event: event) else { return event }
            MainActor.assumeIsolated {
                onChange(spec)
                stopRecording()
            }
            return nil
        }
    }

    private func stopRecording() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        if isRecording {
            onRecordingChanged(false)
        }
        isRecording = false
    }
}

#Preview {
    ShortcutRecorderField(title: "Brighter", shortcut: .defaultBrightnessUp) { _ in }
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}
