import LatteCore
import SwiftUI

/// The Mac scale as a bar with two draggable checkpoints. Between them the
/// Espresso follows the Mac; the tails outside are drawn dark because the
/// Espresso has already hit its floor or ceiling there. A thin tick shows the
/// Mac percentage the Espresso was last written for.
struct BrightnessRangeBar: View {
    @Binding var range: BrightnessRange
    var macPercent: Int?
    var onCommit: () -> Void

    private let positionSize = MenuTheme.Bar.notchSize

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let minX = MenuTheme.Bar.x(forPercent: range.macMinPercent, trackWidth: width)
            let maxX = MenuTheme.Bar.x(forPercent: range.macMaxPercent, trackWidth: width)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(MenuTheme.Palette.blockedTrack)
                    .frame(height: MenuTheme.Bar.trackHeight)
                Capsule()
                    .fill(MenuTheme.Palette.activeTrack)
                    .frame(width: max(maxX - minX, 0), height: MenuTheme.Bar.trackHeight)
                    .offset(x: minX)
                if let macPercent {
                    // Where the Espresso actually is: pinned at a checkpoint once
                    // the Mac has gone past it. Moves only when a write lands.
                    let pinned = min(max(Double(macPercent), range.macMinPercent), range.macMaxPercent)
                    Circle()
                        .fill(MenuTheme.Palette.notch)
                        .frame(width: positionSize, height: positionSize)
                        .offset(x: MenuTheme.Bar.x(forPercent: pinned, trackWidth: width) - positionSize / 2)
                        .animation(MenuTheme.Motion.glide, value: macPercent)
                        .animation(MenuTheme.Motion.glide, value: range)
                        .accessibilityHidden(true)
                }
                handle(at: minX)
                    .gesture(drag(width: width, isUpper: false))
                    .accessibilityLabel("Espresso dimmest at")
                    .accessibilityValue("\(Int(range.macMinPercent.rounded()))% of the Mac's brightness")
                    .accessibilityAdjustableAction { direction in
                        adjust(isUpper: false, by: direction == .increment ? 1 : -1)
                    }
                handle(at: maxX)
                    .gesture(drag(width: width, isUpper: true))
                    .accessibilityLabel("Espresso brightest at")
                    .accessibilityValue("\(Int(range.macMaxPercent.rounded()))% of the Mac's brightness")
                    .accessibilityAdjustableAction { direction in
                        adjust(isUpper: true, by: direction == .increment ? 1 : -1)
                    }
            }
            .frame(height: proxy.size.height, alignment: .center)
        }
        .frame(height: MenuTheme.Bar.rowHeight)
    }

    private func handle(at x: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: MenuTheme.Bar.handleCornerRadius)
        return
            shape
            .fill(Color.white)
            .overlay(shape.strokeBorder(Color.black.opacity(0.15), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.25), radius: 1.5, y: 0.5)
            .frame(width: MenuTheme.Bar.handleWidth, height: MenuTheme.Bar.handleHeight)
            .contentShape(Rectangle().scale(1.6))
            .offset(x: x - MenuTheme.Bar.handleWidth / 2)
    }

    private func drag(width: CGFloat, isUpper: Bool) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                set(isUpper: isUpper, percent: MenuTheme.Bar.percent(forX: value.location.x, trackWidth: width))
            }
            .onEnded { _ in onCommit() }
    }

    private func adjust(isUpper: Bool, by delta: Double) {
        set(isUpper: isUpper, percent: (isUpper ? range.macMaxPercent : range.macMinPercent) + delta)
        onCommit()
    }

    private func set(isUpper: Bool, percent: Double) {
        range = isUpper ? range.settingMax(percent) : range.settingMin(percent)
    }
}

#Preview {
    @Previewable @State var range = BrightnessRange(macMinPercent: 30, macMaxPercent: 90)
    BrightnessRangeBar(range: $range, macPercent: 62) {}
        .frame(width: 280)
        .padding()
}
