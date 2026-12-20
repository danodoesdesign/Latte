import SwiftUI

/// The Control Center module look: a round icon, a title, and the current
/// state beneath it. The circle fills with the accent colour when active,
/// which also marks an open option tray.
struct ControlModuleLabel: View {
    let title: String
    let status: String
    let systemImage: String
    var isActive = false

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(isActive ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .frame(width: MenuTheme.Metrics.moduleIconSize, height: MenuTheme.Metrics.moduleIconSize)
                .background(circleStyle, in: Circle())
            VStack(spacing: 1) {
                Text(title)
                    .font(.callout)
                    .bold()
                Text(status)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .opacity(isEnabled ? 1 : 0.4)
        .contentShape(Rectangle())
    }

    private var circleStyle: AnyShapeStyle {
        isActive ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary)
    }
}

#Preview {
    HStack {
        ControlModuleLabel(title: "Rotation", status: "Landscape", systemImage: "rectangle.portrait.rotate")
        ControlModuleLabel(
            title: "Auto-rotate", status: "On", systemImage: "arrow.triangle.2.circlepath", isActive: true)
    }
    .frame(width: 240)
    .padding()
}
