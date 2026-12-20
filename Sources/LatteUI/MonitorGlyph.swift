import SwiftUI

/// An external monitor: a screen on a short stand. The main display gets a
/// thin bar along its top edge, as System Settings shows it.
struct MonitorGlyph: View {
    var isMain = false

    var body: some View {
        RoundedRectangle(cornerRadius: 2.5)
            .fill(Color(nsColor: .controlBackgroundColor))
            .overlay {
                RoundedRectangle(cornerRadius: 2.5)
                    .strokeBorder(MenuTheme.Palette.label(0.35), lineWidth: 1)
            }
            .overlay(alignment: .top) {
                if isMain {
                    Rectangle()
                        .fill(MenuTheme.Palette.label(0.5))
                        .frame(height: 3)
                        .padding(.horizontal, 1)
                        .padding(.top, 1)
                }
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(MenuTheme.Palette.label(0.35))
                        .frame(width: 4, height: 3)
                    Capsule()
                        .fill(MenuTheme.Palette.label(0.35))
                        .frame(width: 16, height: 2)
                }
                .offset(y: 5)
            }
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack(spacing: 20) {
        MonitorGlyph(isMain: true).frame(width: 96, height: 54)
        MonitorGlyph().frame(width: 96, height: 54)
    }
    .padding()
}
