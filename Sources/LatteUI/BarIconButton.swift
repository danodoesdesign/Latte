import SwiftUI

/// A small icon beside a brightness bar, sized to the bar row and lifted onto
/// the track's centre line.
struct BarIcon: View {
    let systemImage: String
    var tint: Color = .secondary

    var body: some View {
        Image(systemName: systemImage)
            .foregroundStyle(tint)
            .frame(width: MenuTheme.Bar.buttonWidth, height: MenuTheme.Bar.rowHeight)
            .offset(y: -MenuTheme.Bar.iconLift)
    }
}

/// The clickable version: the suns, the Apple mark, the lock, and the reset arrow.
struct BarIconButton: View {
    let systemImage: String
    var tint: Color = .secondary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            BarIcon(systemImage: systemImage, tint: tint)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    HStack {
        BarIcon(systemImage: "cup.and.saucer.fill")
        BarIconButton(systemImage: "sun.min") {}
        BarIconButton(systemImage: "lock.fill", tint: .accentColor) {}
        BarIconButton(systemImage: "arrow.counterclockwise") {}
    }
    .padding()
}
