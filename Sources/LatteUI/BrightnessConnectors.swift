import LatteCore
import SwiftUI

/// Advanced view only: faint dashed ties from each notch on the Mac track
/// down to its Espresso handle.
struct BrightnessConnectors: View {
    var range: BrightnessRange

    var body: some View {
        GeometryReader { proxy in
            let trackLeft = MenuTheme.Bar.iconWidth + MenuTheme.Bar.spacing
            let trackWidth = proxy.size.width - trackLeft - MenuTheme.Bar.spacing - MenuTheme.Bar.buttonWidth
            let macY = MenuTheme.Bar.rowHeight / 2
            let espressoY = MenuTheme.Bar.rowHeight + MenuTheme.Bar.rowSpacing + MenuTheme.Bar.rowHeight / 2
            let minX = trackLeft + MenuTheme.Bar.x(forPercent: range.macMinPercent, trackWidth: trackWidth)
            let maxX = trackLeft + MenuTheme.Bar.x(forPercent: range.macMaxPercent, trackWidth: trackWidth)

            ForEach([minX, maxX], id: \.self) { x in
                Path { path in
                    path.move(to: CGPoint(x: x, y: espressoY))
                    path.addLine(to: CGPoint(x: x, y: macY + 4))
                }
                .stroke(
                    MenuTheme.Palette.label(0.22),
                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [2, 3])
                )
            }
            .animation(MenuTheme.Motion.glide, value: range)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#Preview {
    BrightnessConnectors(range: BrightnessRange(macMinPercent: 30, macMaxPercent: 90))
        .frame(width: MenuTheme.Metrics.width, height: MenuTheme.Bar.rowHeight * 2 + MenuTheme.Bar.rowSpacing)
        .padding()
}
