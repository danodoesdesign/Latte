import SwiftUI

/// The faint dot grid behind the arrangement canvas.
struct DotGrid: View {
    var spacing: CGFloat = 10
    var dotSize: CGFloat = 1.5

    var body: some View {
        Canvas { context, size in
            let color = MenuTheme.Palette.label(0.18)
            var x = spacing / 2
            while x < size.width {
                var y = spacing / 2
                while y < size.height {
                    let rect = CGRect(x: x - dotSize / 2, y: y - dotSize / 2, width: dotSize, height: dotSize)
                    context.fill(Path(ellipseIn: rect), with: .color(color))
                    y += spacing
                }
                x += spacing
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#Preview {
    DotGrid()
        .frame(width: 200, height: 100)
        .padding()
}
