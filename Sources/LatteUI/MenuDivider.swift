import SwiftUI

/// An inset divider, matching the separators between sections of the Wi-Fi menu.
struct MenuDivider: View {
    var body: some View {
        Divider()
            .padding(.horizontal, MenuTheme.Metrics.contentInset)
    }
}

#Preview {
    MenuDivider()
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}
