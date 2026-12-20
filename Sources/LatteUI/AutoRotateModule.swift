import SwiftUI

/// Toggles orientation-sensor polling; the circle fills while it is on.
struct AutoRotateModule: View {
    @Bindable var model: DisplayControlModel

    var body: some View {
        Button(action: toggle) {
            ControlModuleLabel(
                title: "Auto-rotate",
                status: model.autoRotateEnabled ? "On" : "Off",
                systemImage: "arrow.triangle.2.circlepath",
                isActive: model.autoRotateEnabled
            )
        }
        .accessibilityValue(model.autoRotateEnabled ? "On" : "Off")
        .contextMenu {
            Toggle(isOn: isEnabled(true)) {
                Label("On", systemImage: "arrow.triangle.2.circlepath")
            }
            Toggle(isOn: isEnabled(false)) {
                Label("Off", systemImage: "pause")
            }
        }
        .disabled(!model.isConnected || !model.autoRotateAvailable)
    }

    private func isEnabled(_ value: Bool) -> Binding<Bool> {
        Binding(
            get: { model.autoRotateEnabled == value },
            set: { _ in model.setAutoRotateEnabled(value) }
        )
    }

    private func toggle() {
        model.setAutoRotateEnabled(!model.autoRotateEnabled)
    }
}

#Preview {
    HStack {
        AutoRotateModule(model: .preview(.connected))
        AutoRotateModule(model: .preview(.tray))
    }
    .frame(width: 240)
    .padding()
}
