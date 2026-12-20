import LatteCore
import SwiftUI

/// The row of round module buttons plus the option tray that scales out from
/// whichever of Arrangement or Rotation was clicked.
struct ControlModulesView: View {
    @Bindable var model: DisplayControlModel

    @State private var expandedModule: ControlModule?

    init(model: DisplayControlModel, initiallyExpandedModule: ControlModule? = nil) {
        self.model = model
        _expandedModule = State(initialValue: initiallyExpandedModule)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: MenuTheme.Metrics.sectionSpacing) {
            HStack(alignment: .top, spacing: 4) {
                Button(action: { toggle(.arrangement) }) {
                    ControlModuleLabel(
                        title: "Arrangement",
                        status: model.currentArrangement?.title ?? "Custom",
                        systemImage: "rectangle.on.rectangle",
                        isActive: expandedModule == .arrangement
                    )
                }
                .accessibilityValue(model.currentArrangement?.title ?? "Custom")
                .accessibilityHint("Shows the four positions")
                .contextMenu {
                    ForEach(DisplayArrangement.allCases) { arrangement in
                        Toggle(isOn: isCurrent(arrangement)) {
                            Label(arrangement.title, systemImage: arrangement.systemImage)
                        }
                    }
                }
                .disabled(!arrangementEnabled)

                Button(action: { toggle(.rotation) }) {
                    ControlModuleLabel(
                        title: "Rotation",
                        status: model.macOSRotation.title,
                        systemImage: "rectangle.portrait.rotate",
                        isActive: expandedModule == .rotation
                    )
                }
                .accessibilityValue(model.macOSRotation.title)
                .accessibilityHint("Shows the four rotations")
                .contextMenu {
                    ForEach(DisplayRotation.allCases) { rotation in
                        Toggle(isOn: isCurrent(rotation)) {
                            Label(rotation.title, systemImage: rotation.systemImage)
                        }
                    }
                }
                .disabled(!rotationEnabled)

                AutoRotateModule(model: model)
            }
            .buttonStyle(.plain)
            .padding(.vertical, 4)

            if let expandedModule {
                ModuleOptionsTray(model: model, module: expandedModule, dismiss: collapse)
                    .padding(.horizontal, MenuTheme.Metrics.rowHorizontalPadding)
                    .transition(
                        .scale(scale: 0.6, anchor: trayAnchor(for: expandedModule))
                            .combined(with: .opacity)
                    )
            }

            if let arrangementNote = model.arrangementNote {
                Text(arrangementNote)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, MenuTheme.Metrics.rowHorizontalPadding)
            }

            if let arrangementErrorMessage = model.arrangementErrorMessage {
                Text(arrangementErrorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Arrangement error: \(arrangementErrorMessage)")
                    .padding(.horizontal, MenuTheme.Metrics.rowHorizontalPadding)
            }
        }
        .onChange(of: arrangementAvailable) { _, isAvailable in
            if !isAvailable, expandedModule == .arrangement { collapse() }
        }
        .onChange(of: model.isConnected) { _, isConnected in
            if !isConnected { collapse() }
        }
    }

    private var arrangementAvailable: Bool {
        model.isConnected && model.arrangementAvailable
    }

    private var arrangementEnabled: Bool {
        model.isConnected && model.arrangementAvailable
    }

    private var rotationEnabled: Bool {
        model.isConnected
    }

    /// The tray grows out of the module that opened it: first third for
    /// Arrangement, middle third for Rotation.
    private func trayAnchor(for module: ControlModule) -> UnitPoint {
        UnitPoint(x: module == .arrangement ? 1 / 6 : 0.5, y: 0)
    }

    /// Right-click menu items: choosing any item, checked or not, applies it.
    private func isCurrent(_ arrangement: DisplayArrangement) -> Binding<Bool> {
        Binding(
            get: { model.currentArrangement == arrangement },
            set: { _ in
                Task { await model.arrange(.centered(arrangement)) }
            }
        )
    }

    private func isCurrent(_ rotation: DisplayRotation) -> Binding<Bool> {
        Binding(
            get: { model.macOSRotation == rotation },
            set: { _ in
                Task { await model.rotate(to: rotation) }
            }
        )
    }

    private func toggle(_ module: ControlModule) {
        withAnimation(MenuTheme.Motion.reveal) {
            expandedModule = expandedModule == module ? nil : module
        }
    }

    private func collapse() {
        withAnimation(MenuTheme.Motion.quick) {
            expandedModule = nil
        }
    }
}

#Preview("Arrangement tray") {
    ControlModulesView(model: .preview(.tray), initiallyExpandedModule: .arrangement)
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}

#Preview("Rotation tray") {
    ControlModulesView(model: .preview(.rotationTray), initiallyExpandedModule: .rotation)
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}
