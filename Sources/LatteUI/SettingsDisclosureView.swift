import SwiftUI

/// A "Settings" row that expands in place, like "Other Networks" in the
/// system Wi-Fi menu, to reveal the less frequently used options.
struct SettingsDisclosureView: View {
    @Bindable var model: DisplayControlModel

    @State private var isExpanded: Bool

    init(model: DisplayControlModel, initiallyExpanded: Bool = false) {
        self.model = model
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: MenuTheme.Metrics.sectionSpacing) {
            Button(action: toggleExpanded) {
                HStack {
                    Text("Settings")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(.menuRow)
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

            if isExpanded {
                VStack(alignment: .leading, spacing: MenuTheme.Metrics.settingSpacing) {
                    ShortcutSettingsView(model: model)
                        .padding(.horizontal, MenuTheme.Metrics.rowHorizontalPadding)

                    Divider()
                        .padding(.horizontal, MenuTheme.Metrics.rowHorizontalPadding)

                    MenuBarIconPicker(model: model)
                        .padding(.horizontal, MenuTheme.Metrics.rowHorizontalPadding)

                    Divider()
                        .padding(.horizontal, MenuTheme.Metrics.rowHorizontalPadding)

                    VStack(alignment: .leading, spacing: MenuTheme.Metrics.settingSpacing) {
                        SettingRow(title: "Launch at login", isOn: launchAtLogin)

                        SettingRow(
                            title: "Keep arrangement after rotation",
                            description: "Restores the position you last chose for each orientation.",
                            isOn: $model.keepArrangementAfterRotation
                        )
                        .onChange(of: model.keepArrangementAfterRotation) { _, isEnabled in
                            model.setKeepArrangementAfterRotation(isEnabled)
                        }
                        .disabled(
                            !model.isConnected
                                || (!model.arrangementAvailable && !model.keepArrangementAfterRotation)
                        )

                        SettingRow(
                            title: "Show only while display is connected",
                            description: "Open Latte again to bring it back.",
                            isOn: showOnlyWhenConnected
                        )
                    }
                    .padding(.horizontal, MenuTheme.Metrics.rowHorizontalPadding)
                }
                .padding(.top, 2)
                .padding(.bottom, 6)
                .transition(.opacity)
            }
        }
    }

    /// Registers or unregisters the login item and reflects the real
    /// `SMAppService` status afterwards, so a failed registration cannot leave
    /// the switch showing On.
    private var launchAtLogin: Binding<Bool> {
        Binding(
            get: { model.launchAtLoginEnabled },
            set: { model.setLaunchAtLoginEnabled($0) }
        )
    }

    private var showOnlyWhenConnected: Binding<Bool> {
        Binding(
            get: { model.showOnlyWhenConnected },
            set: { model.setShowOnlyWhenConnected($0) }
        )
    }

    private func toggleExpanded() {
        withAnimation(MenuTheme.Motion.quick) {
            isExpanded.toggle()
        }
    }
}

#Preview {
    SettingsDisclosureView(model: .preview(.settings), initiallyExpanded: true)
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}
