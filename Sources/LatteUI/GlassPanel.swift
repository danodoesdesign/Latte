import SwiftUI

/// A rounded Liquid Glass panel for the option trays. Both trays get the same
/// glass and the same soft shadow, whatever their height or content.
struct GlassPanel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(MenuTheme.Metrics.trayPadding)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: MenuTheme.Metrics.trayCornerRadius))
            .shadow(color: .black.opacity(0.14), radius: 8, y: 3)
    }
}

#Preview {
    GlassPanel {
        Text("Glass")
            .frame(width: 200)
    }
    .padding()
}
