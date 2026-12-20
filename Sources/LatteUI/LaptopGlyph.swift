import SwiftUI

/// The built-in display drawn as a MacBook: a screen with a thin base below.
struct LaptopGlyph: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(Color(nsColor: .controlBackgroundColor))
            .overlay {
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(MenuTheme.Palette.label(0.35), lineWidth: 1)
            }
            .overlay(alignment: .top) {
                Capsule()
                    .fill(MenuTheme.Palette.label(0.35))
                    .frame(width: 10, height: 2)
                    .padding(.top, 1.5)
            }
            .overlay(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(MenuTheme.Palette.label(0.35))
                    .frame(height: 3)
                    .padding(.horizontal, -6)
                    .offset(y: 3)
            }
            .accessibilityHidden(true)
    }
}

#Preview {
    LaptopGlyph()
        .frame(width: 86, height: 56)
        .padding()
}
