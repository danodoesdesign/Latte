import LatteCore
import SwiftUI

/// The glass tray of four options for the expanded module. Choosing one
/// applies it and closes the tray.
struct ModuleOptionsTray: View {
    @Bindable var model: DisplayControlModel
    let module: ControlModule
    let dismiss: () -> Void

    var body: some View {
        GlassPanel {
            switch module {
            case .arrangement:
                VStack(spacing: 10) {
                    HStack(alignment: .top, spacing: 4) {
                        ForEach(DisplayArrangement.allCases) { arrangement in
                            ModuleOptionButton(
                                title: arrangement.title,
                                systemImage: arrangement.systemImage,
                                isSelected: model.currentArrangement == arrangement
                            ) {
                                apply(.centered(arrangement))
                            }
                        }
                    }
                    ArrangementCanvas(model: model) { placement in
                        apply(placement, fromDrag: true)
                    }
                }
            case .rotation:
                HStack(alignment: .top, spacing: 4) {
                    ForEach(DisplayRotation.allCases) { rotation in
                        ModuleOptionButton(
                            title: "\(rotation.rawValue)°",
                            systemImage: "display",
                            iconRotation: .degrees(Double(rotation.rawValue)),
                            accessibilityLabel: rotation.title,
                            isSelected: model.macOSRotation == rotation
                        ) {
                            rotate(to: rotation)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(module == .arrangement ? "Arrangement options" : "Rotation options")
    }

    /// The tray stays open after a choice so the result stays visible; the
    /// user closes it by clicking the module again or clicking away.
    private func apply(_ placement: DisplayPlacement, fromDrag: Bool = false) {
        Task {
            await model.arrange(placement)
        }
    }

    private func rotate(to rotation: DisplayRotation) {
        Task {
            await model.rotate(to: rotation)
        }
    }
}

#Preview {
    ModuleOptionsTray(model: .preview(.tray), module: .arrangement) {}
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}
