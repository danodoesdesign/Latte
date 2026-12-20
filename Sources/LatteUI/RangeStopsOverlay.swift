import LatteCore
import SwiftUI

/// The Espresso's two checkpoints drawn as small white notches inside the Mac
/// slider's track, and, while the range lock is on, hazard stripes over the
/// parts of the track the lock keeps the Mac away from. Both sit above the
/// track but under the slider's knob, as if the slider drew them itself: the
/// overlay is masked with a knob-shaped hole that follows the knob. The
/// notches can be dragged; a notch stays a notch while it moves.
struct RangeStopsOverlay: View {
    @Binding var range: BrightnessRange
    var macPercent: Double
    var isLocked = false
    var onCommit: () -> Void

    @State private var dragging: Stop?

    private enum Stop { case lower, upper }

    private let notchSize = MenuTheme.Bar.notchSize
    private let hitWidth: CGFloat = 14
    private static let space = "brightness-track"

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let knobX = MenuTheme.Bar.x(forPercent: macPercent, trackWidth: width)
            let minX = MenuTheme.Bar.x(forPercent: range.macMinPercent, trackWidth: width)
            let maxX = MenuTheme.Bar.x(forPercent: range.macMaxPercent, trackWidth: width)
            ZStack(alignment: .leading) {
                if isLocked {
                    // Wash out the parts of the track the lock keeps the Mac
                    // away from. Rounded only at the track's own ends, square
                    // where they meet the notches, and a touch oversized so no
                    // accent colour bleeds around the edges.
                    let radius = MenuTheme.Bar.trackHeight / 2
                    let height = MenuTheme.Bar.trackHeight
                    LockedTail(shape: UnevenRoundedRectangle(topLeadingRadius: radius, bottomLeadingRadius: radius))
                        .frame(width: max(minX, 0), height: height)
                    LockedTail(shape: UnevenRoundedRectangle(bottomTrailingRadius: radius, topTrailingRadius: radius))
                        .frame(width: max(width - maxX, 0), height: height)
                        .offset(x: maxX)
                }
                stop(.lower, percent: range.macMinPercent, width: width, knobX: knobX)
                stop(.upper, percent: range.macMaxPercent, width: width, knobX: knobX)
            }
            .animation(MenuTheme.Motion.quick, value: isLocked)
            // The full track, not just the widest child, so the mask covers
            // everything the offsets place further right.
            .frame(width: width, height: proxy.size.height, alignment: .leading)
            .mask { knobCutout(knobX: knobX) }
        }
        .coordinateSpace(name: Self.space)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func stop(_ which: Stop, percent: Double, width: CGFloat, knobX: CGFloat) -> some View {
        let x = MenuTheme.Bar.x(forPercent: percent, trackWidth: width)
        let isDragging = dragging == which
        // Under the knob the notch is hidden by the cutout and hands the
        // click to the knob.
        let underKnob = !isDragging && abs(x - knobX) < MenuTheme.Bar.knobWidth / 2 + notchSize
        Circle()
            .fill(Color.white)
            .frame(width: notchSize, height: notchSize)
            .frame(width: hitWidth, height: MenuTheme.Bar.rowHeight)
            .contentShape(Rectangle())
            .allowsHitTesting(!underKnob)
            .offset(x: x - hitWidth / 2)
            .gesture(
                // Absolute pointer position in the track, so the notch follows
                // the mouse exactly rather than compounding its own movement.
                DragGesture(minimumDistance: 1, coordinateSpace: .named(Self.space))
                    .onChanged { value in
                        dragging = which
                        set(which, percent: MenuTheme.Bar.percent(forX: value.location.x, trackWidth: width))
                    }
                    .onEnded { _ in
                        dragging = nil
                        onCommit()
                    }
            )
            .accessibilityLabel(which == .lower ? "Espresso dimmest at" : "Espresso brightest at")
            .accessibilityValue("\(Int(percent.rounded()))% of the Mac's brightness")
            .accessibilityAdjustableAction { direction in
                set(which, percent: percent + (direction == .increment ? 1 : -1))
                onCommit()
            }
    }

    /// Everything except the knob. Wider than the knob by a couple of points
    /// each side so its edge and shadow never catch a sliver of stripe or notch.
    private func knobCutout(knobX: CGFloat) -> some View {
        let holeWidth = MenuTheme.Bar.knobWidth + 4
        return ZStack(alignment: .leading) {
            Rectangle()
            Rectangle()
                .frame(width: holeWidth)
                .offset(x: knobX - holeWidth / 2)
                .blendMode(.destinationOut)
        }
        .compositingGroup()
    }

    private func set(_ which: Stop, percent: Double) {
        range = which == .lower ? range.settingMin(percent) : range.settingMax(percent)
    }
}

/// A washed-out stretch of the Mac track with diagonal hazard stripes.
private struct LockedTail<S: Shape>: View {
    let shape: S

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        shape
            .fill(MenuTheme.Palette.lockedTail(for: colorScheme))
            .overlay {
                HazardStripes()
                    .clipShape(shape)
            }
            // Purely decorative: clicks and drags go through to the slider.
            .allowsHitTesting(false)
    }
}

/// Thin 45° stripes, like a warning strip, in a low-contrast label colour.
private struct HazardStripes: View {
    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 5
            let color = MenuTheme.Palette.label(0.35)
            var x = -size.height
            while x < size.width + size.height {
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                context.stroke(path, with: .color(color), lineWidth: 1.5)
                x += spacing
            }
        }
        .allowsHitTesting(false)
    }
}

#Preview {
    @Previewable @State var range = BrightnessRange(macMinPercent: 30, macMaxPercent: 90)
    RangeStopsOverlay(range: $range, macPercent: 62, isLocked: true) {}
        .frame(width: 280, height: MenuTheme.Bar.rowHeight)
        .padding()
}
