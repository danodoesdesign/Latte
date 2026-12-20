import SwiftUI

/// One choice inside a `ModuleOptionsTray`: a small round icon with a label.
struct ModuleOptionButton: View {
    let title: String
    let systemImage: String
    var iconRotation: Angle = .zero
    var accessibilityLabel: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .medium))
                    .rotationEffect(iconRotation)
                    // Explicit colours: inside a glass panel the hierarchical
                    // styles turn vibrant and wash out to white.
                    .foregroundStyle(isSelected ? Color.white : Color(nsColor: .labelColor))
                    .frame(width: MenuTheme.Metrics.optionIconSize, height: MenuTheme.Metrics.optionIconSize)
                    .background(
                        isSelected ? Color.accentColor : Color(nsColor: .quaternaryLabelColor),
                        in: Circle()
                    )
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(Color(nsColor: isSelected ? .labelColor : .secondaryLabelColor))
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel ?? title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    HStack {
        ModuleOptionButton(title: "Above", systemImage: "arrow.up", isSelected: true) {}
        ModuleOptionButton(
            title: "90°", systemImage: "display", iconRotation: .degrees(90), accessibilityLabel: "Portrait 90°",
            isSelected: false
        ) {}
    }
    .frame(width: 200)
    .padding()
}
