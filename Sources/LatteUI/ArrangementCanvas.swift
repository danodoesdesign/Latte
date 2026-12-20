import LatteCore
import SwiftUI

/// A miniature of every active display on a dot grid, like the Displays pane
/// in System Settings. Drag the Espresso anywhere; on release it snaps flush to
/// the nearest free side of the nearest display and that position is applied.
struct ArrangementCanvas: View {
    @Bindable var model: DisplayControlModel
    let apply: (DisplayPlacement) -> Void

    @State private var dragTranslation: CGSize = .zero
    @State private var isDragging = false
    @State private var optimisticPlacement: DisplayPlacement?

    private let size = CGSize(width: MenuTheme.Metrics.canvasWidth, height: MenuTheme.Metrics.canvasHeight)

    var body: some View {
        ZStack {
            // A neutral, slightly darker well in both appearances, so the
            // canvas never reads as a white tint over the glass.
            RoundedRectangle(cornerRadius: 10)
                .fill(MenuTheme.Palette.canvasWell)
            DotGrid()
                .clipShape(RoundedRectangle(cornerRadius: 10))
            if let layout {
                ForEach(layout.others, id: \.display.id) { item in
                    Group {
                        if item.display.kind == .builtIn {
                            LaptopGlyph()
                        } else {
                            MonitorGlyph(isMain: item.display.isMain)
                        }
                    }
                    .frame(width: item.rect.width, height: item.rect.height)
                    .position(x: item.rect.midX, y: item.rect.midY)
                }

                if isDragging, let preview = layout.snapPreview {
                    RoundedRectangle(cornerRadius: 3)
                        .strokeBorder(Color.accentColor.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                        .frame(width: preview.width, height: preview.height)
                        .position(x: preview.midX, y: preview.midY)
                }

                EspressoGlyph(isActive: isDragging)
                    .frame(width: layout.target.width, height: layout.target.height)
                    .position(x: layout.target.midX, y: layout.target.midY)
                    .gesture(dragGesture(scale: layout.scale))
                    .help("Drag to position the Espresso against another display")
            } else {
                Text("Arrangement is unavailable")
                    .font(.footnote)
                    .foregroundStyle(Color(nsColor: .secondaryLabelColor))
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(isDragging ? nil : MenuTheme.Motion.quick, value: layout?.target)
        .onChange(of: model.isWorking) { _, isWorking in
            if isWorking {
                // An operation started mid-drag (for example an auto-rotation);
                // the gesture will not end normally, so drop its state.
                isDragging = false
                dragTranslation = .zero
            } else {
                optimisticPlacement = nil
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Arrangement canvas")
        .accessibilityValue(model.currentPlacement?.title ?? "Custom")
        .accessibilityHint("Use the Above, Below, Left, and Right buttons to move the display")
    }

    // MARK: Layout

    private struct OtherDisplay: Equatable {
        var display: LayoutDisplay
        var rect: CGRect
    }

    private struct Layout: Equatable {
        var scale: CGFloat
        var others: [OtherDisplay]
        var target: CGRect
        var snapPreview: CGRect?
    }

    /// Canvas rectangles for every display, scaled so the Espresso fits on any
    /// side of the other displays. The other displays never move, so the
    /// mapping is stable during a drag.
    private var layout: Layout? {
        guard let model = model.layout, let espresso = model.espresso, let bounds = anchorsBounds(model) else {
            return nil
        }
        let tw = CGFloat(espresso.frame.width), th = CGFloat(espresso.frame.height)
        let extended = bounds.insetBy(dx: -tw, dy: -th)
        let scale = min(size.width / extended.width, size.height / extended.height) * 0.94
        let translation = CGSize(
            width: size.width / 2 - extended.midX * scale,
            height: size.height / 2 - extended.midY * scale
        )

        func canvasRect(_ points: CGRect) -> CGRect {
            CGRect(
                x: points.minX * scale + translation.width,
                y: points.minY * scale + translation.height,
                width: points.width * scale,
                height: points.height * scale
            )
        }
        func rect(_ frame: DisplayFrame) -> CGRect {
            CGRect(
                x: CGFloat(frame.origin.x), y: CGFloat(frame.origin.y), width: CGFloat(frame.width),
                height: CGFloat(frame.height))
        }

        let restingOrigin = restingOrigin(in: model)
        var target = canvasRect(CGRect(x: CGFloat(restingOrigin.x), y: CGFloat(restingOrigin.y), width: tw, height: th))
        var snapPreview: CGRect?
        if isDragging {
            target = target.offsetBy(dx: dragTranslation.width, dy: dragTranslation.height)
            if let snapped = snappedPlacement(in: model, restingOrigin: restingOrigin, scale: scale),
                let origin = model.origin(for: snapped)
            {
                snapPreview = canvasRect(CGRect(x: CGFloat(origin.x), y: CGFloat(origin.y), width: tw, height: th))
            }
        }

        return Layout(
            scale: scale,
            others: model.anchors.map { OtherDisplay(display: $0, rect: canvasRect(rect($0.frame))) },
            target: target,
            snapPreview: snapPreview
        )
    }

    private func anchorsBounds(_ layout: DisplayLayout) -> CGRect? {
        let rects = layout.anchors.map {
            CGRect(
                x: CGFloat($0.frame.origin.x), y: CGFloat($0.frame.origin.y), width: CGFloat($0.frame.width),
                height: CGFloat($0.frame.height))
        }
        guard let first = rects.first else { return nil }
        return rects.dropFirst().reduce(first) { $0.union($1) }
    }

    private func restingOrigin(in layout: DisplayLayout) -> DisplayOrigin {
        if let placement = optimisticPlacement ?? model.currentPlacement, let origin = layout.origin(for: placement) {
            return origin
        }
        return layout.espresso?.frame.origin ?? DisplayOrigin(x: 0, y: 0)
    }

    private func snappedPlacement(
        in layout: DisplayLayout, restingOrigin: DisplayOrigin, scale: CGFloat
    ) -> DisplayPlacement? {
        let proposed = DisplayOrigin(
            x: Int32(clamping: Int((CGFloat(restingOrigin.x) + dragTranslation.width / scale).rounded())),
            y: Int32(clamping: Int((CGFloat(restingOrigin.y) + dragTranslation.height / scale).rounded()))
        )
        return layout.snappedPlacement(forProposedOrigin: proposed)
    }

    private func dragGesture(scale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                isDragging = true
                dragTranslation = value.translation
            }
            .onEnded { _ in
                defer {
                    isDragging = false
                    dragTranslation = .zero
                }
                guard let layout = model.layout else { return }
                let resting = restingOrigin(in: layout)
                guard let placement = snappedPlacement(in: layout, restingOrigin: resting, scale: scale) else { return }
                optimisticPlacement = placement
                if placement != model.currentPlacement {
                    apply(placement)
                }
            }
    }
}

#Preview("Work desk") {
    ArrangementCanvas(model: .preview(.workDesk)) { _ in }
        .padding()
}
