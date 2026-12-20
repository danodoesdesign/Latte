import SwiftUI

/// The Espresso drawn as a thin-bezel panel on its magnetic stand. Highlights
/// while being dragged.
struct EspressoGlyph: View {
    var isActive = false

    var body: some View {
        RoundedRectangle(cornerRadius: 2.5)
            .fill(isActive ? Color.accentColor.opacity(0.9) : Color.accentColor.opacity(0.7))
            .overlay {
                RoundedRectangle(cornerRadius: 2.5)
                    .strokeBorder(MenuTheme.Palette.label(0.45), lineWidth: 1.5)
            }
            .overlay(alignment: .bottom) {
                Capsule()
                    .fill(MenuTheme.Palette.label(0.45))
                    .frame(width: 14, height: 2)
                    .offset(y: 2.5)
            }
            .shadow(color: .black.opacity(isActive ? 0.25 : 0), radius: 4, y: 2)
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack(spacing: 20) {
        EspressoGlyph().frame(width: 96, height: 54)
        EspressoGlyph(isActive: true).frame(width: 54, height: 96)
    }
    .padding()
}
