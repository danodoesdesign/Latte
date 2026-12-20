import AppKit
import LatteUI
import SwiftUI

// Renders every PreviewState in light and dark appearance to PNG files.
// Usage: swift run RenderPreviews <output-directory>

let outputDirectory = CommandLine.arguments.dropFirst().first ?? "build/previews"
try FileManager.default.createDirectory(atPath: outputDirectory, withIntermediateDirectories: true)
NSApplication.shared.setActivationPolicy(.prohibited)

@MainActor func render(state: PreviewState, dark: Bool) throws {
    let model = DisplayControlModel.preview(state)
    let host = NSHostingView(
        rootView: MenuContentView(
            model: model,
            settingsInitiallyExpanded: state.settingsExpanded,
            initiallyExpandedModule: state.expandedModule
        ))
    let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    host.appearance = appearance
    let size = host.fittingSize
    let frame = NSRect(origin: .zero, size: size)
    let effect = NSVisualEffectView(frame: frame)
    effect.material = .popover
    effect.state = .active
    effect.blendingMode = .behindWindow
    effect.wantsLayer = true
    effect.layer?.cornerRadius = 12
    effect.appearance = appearance
    host.frame = frame
    effect.addSubview(host)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.appearance = appearance
    window.contentView = effect
    window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
    window.orderBack(nil)
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.6))
    effect.layoutSubtreeIfNeeded()
    let scale = 2
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(size.width) * scale,
        pixelsHigh: Int(size.height) * scale,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = size
    effect.cacheDisplay(in: effect.bounds, to: rep)
    let png = rep.representation(using: .png, properties: [:])!
    let name = "\(state.rawValue)-\(dark ? "dark" : "light").png"
    try png.write(to: URL(fileURLWithPath: outputDirectory).appending(path: name))
    window.orderOut(nil)
    print("wrote \(name) \(Int(size.width))x\(Int(size.height))")
}

for state in PreviewState.allCases {
    for dark in [true, false] {
        try render(state: state, dark: dark)
    }
}
