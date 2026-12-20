import SwiftUI

/// A round symbol swatch used by `MenuBarIconPicker`.
struct IconChoiceButton: View {
    let systemImage: String
    let accessibilityLabel: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .frame(width: MenuTheme.Metrics.iconChoiceSize, height: MenuTheme.Metrics.iconChoiceSize)
                .background(
                    isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary),
                    in: Circle()
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    HStack {
        IconChoiceButton(systemImage: "display", accessibilityLabel: "display", isSelected: true) {}
        IconChoiceButton(systemImage: "mug.fill", accessibilityLabel: "mug", isSelected: false) {}
    }
    .padding()
}
