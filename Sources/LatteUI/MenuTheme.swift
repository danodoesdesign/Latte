import SwiftUI

/// Every shared number, colour, and animation in the menu, so the views read
/// as one system and a change lands everywhere at once.
enum MenuTheme {
    /// Menu layout: the popover width and the insets that line sections up.
    enum Metrics {
        /// Overall popover width, matching the system Wi-Fi and Display menus.
        static let width: CGFloat = 320
        /// Horizontal inset for section content and dividers.
        static let contentInset: CGFloat = 14
        /// Horizontal inset for hover-highlighted rows; the row's own padding
        /// brings its text back in line with `contentInset`.
        static let rowInset: CGFloat = 6
        static let rowHorizontalPadding: CGFloat = 8
        static let rowVerticalPadding: CGFloat = 5
        static let rowCornerRadius: CGFloat = 6
        static let verticalInset: CGFloat = 10
        static let sectionSpacing: CGFloat = 8
        /// Vertical spacing between rows inside the expanded Settings section.
        static let settingSpacing: CGFloat = 14
        /// Diameter of the round Control Center–style module buttons.
        static let moduleIconSize: CGFloat = 44
        /// Diameter of the smaller icons inside an option tray.
        static let optionIconSize: CGFloat = 32
        static let trayPadding: CGFloat = 10
        static let trayCornerRadius: CGFloat = 14
        /// Size of the drag-to-arrange canvas inside the Arrangement tray.
        static let canvasWidth: CGFloat = 272
        static let canvasHeight: CGFloat = 168
        /// Diameter of the menu-bar icon choices in Settings.
        static let iconChoiceSize: CGFloat = 30
    }

    /// Geometry shared by the brightness bars, so the Mac slider, the
    /// Espresso range bar, the notches, and the ties all line up.
    enum Bar {
        static let iconWidth: CGFloat = 18
        static let buttonWidth: CGFloat = 18
        static let spacing: CGFloat = 8
        static let rowHeight: CGFloat = 24
        static let rowSpacing: CGFloat = 10
        /// Half the slider knob: the knob's centre runs from this inset to
        /// width minus this inset, and the range bar's handles follow suit.
        static let knobInset: CGFloat = 12
        static let trackHeight: CGFloat = 6
        /// The system slider's knob, measured from a render of the large
        /// control: the cutout that keeps overlays beneath it is sized from this.
        static let knobWidth: CGFloat = 24
        /// The system slider knob is a wide pill; the range handles echo it.
        static let handleWidth: CGFloat = 20
        static let handleHeight: CGFloat = 16
        static let handleCornerRadius: CGFloat = 7
        /// Nudge for the icons beside the bars: the slider's track sits a
        /// little above the centre of its frame.
        static let iconLift: CGFloat = 2
        /// The notches on the Mac bar and the Espresso's position dot.
        static let notchSize: CGFloat = 5

        /// Horizontal position of a percentage within a track of `trackWidth`.
        static func x(forPercent percent: Double, trackWidth: CGFloat) -> CGFloat {
            knobInset + CGFloat(min(max(percent, 0), 100) / 100) * (trackWidth - 2 * knobInset)
        }

        /// The percentage under a horizontal position, the inverse of `x(forPercent:)`.
        static func percent(forX x: CGFloat, trackWidth: CGFloat) -> Double {
            let usable = max(trackWidth - 2 * knobInset, 1)
            return Double((x - knobInset) / usable) * 100
        }
    }

    enum Palette {
        /// The label colour at an opacity: outlines, grids, and washes.
        static func label(_ opacity: Double) -> Color {
            Color(nsColor: .labelColor).opacity(opacity)
        }

        /// Track the display cannot move through.
        static let blockedTrack = label(0.28)
        /// The Espresso's reachable span: solid and muted, not the accent blue.
        static let activeTrack = label(0.5)
        /// The wash over the Mac track's ends while the range lock holds the
        /// Mac away from them. It must read as a greyed-out stretch in both
        /// appearances: in dark mode the window colour dims the accent fill,
        /// but in light mode it would only brighten the track, so a grey
        /// wash darkens it instead.
        static func lockedTail(for scheme: ColorScheme) -> Color {
            scheme == .dark
                ? Color(nsColor: .windowBackgroundColor).opacity(0.78)
                : Color(nsColor: .systemGray).opacity(0.85)
        }
        /// Notches on the Mac bar, the Espresso's position dot, and handles.
        static let notch = Color.white
        /// The arrangement canvas well: a neutral, slightly darker area in both
        /// appearances, so it never reads as a white tint over the glass.
        static let canvasWell = Color.black.opacity(0.10)
    }

    enum Motion {
        /// Trays, the advanced brightness rows, and Settings opening.
        static let reveal = Animation.snappy(duration: 0.28, extraBounce: 0.1)
        /// Small state changes: toggles, dimming, collapsing.
        static let quick = Animation.snappy(duration: 0.2)
        /// Dots and handles gliding to a new position.
        static let glide = Animation.snappy(duration: 0.35)
    }
}
