import AppKit
import SwiftUI

/// Four preset menu-bar symbols plus an "…" choice that accepts any SF Symbol
/// name or a glyph pasted from the SF Symbols app.
struct MenuBarIconPicker: View {
    @Bindable var model: DisplayControlModel

    @State private var isEnteringCustom = false
    @State private var customInput = ""
    @State private var rejected = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Menu bar icon")
                Text("Pick a preset or choose any SF Symbol.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 8) {
                ForEach(DisplayControlModel.presetMenuBarSymbols, id: \.self) { symbol in
                    IconChoiceButton(
                        systemImage: symbol,
                        accessibilityLabel: symbol,
                        isSelected: !isEnteringCustom && model.menuBarSymbol == .name(symbol)
                    ) {
                        choosePreset(symbol)
                    }
                }
                IconChoiceButton(
                    systemImage: "ellipsis",
                    accessibilityLabel: "Custom symbol",
                    isSelected: isEnteringCustom || usesCustomSymbol
                ) {
                    toggleCustomEntry()
                }
            }

            if isEnteringCustom {
                HStack(spacing: 6) {
                    TextField("Paste a symbol or type its name", text: $customInput)
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                        .onSubmit(applyCustom)
                    Button("Use", action: applyCustom)
                        .controlSize(.small)
                        .disabled(customInput.trimmingCharacters(in: .whitespaces).isEmpty)
                    Button("Find…", action: openSFSymbols)
                        .controlSize(.small)
                        .help("Open the SF Symbols app, or its download page if it is not installed")
                }
                Text(
                    rejected
                        ? "That is not an SF Symbol. Copy one from the SF Symbols app (Copy Symbol or Copy Name) and paste it here."
                        : "Copy any symbol or its name from the SF Symbols app and paste it here."
                )
                .font(.footnote)
                .foregroundStyle(rejected ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var usesCustomSymbol: Bool {
        switch model.menuBarSymbol {
        case .name(let name):
            !DisplayControlModel.presetMenuBarSymbols.contains(name)
        case .glyph:
            true
        }
    }

    private func choosePreset(_ symbol: String) {
        model.setMenuBarSymbol(from: symbol)
        isEnteringCustom = false
        rejected = false
    }

    private func toggleCustomEntry() {
        if !isEnteringCustom, usesCustomSymbol, case .name(let name) = model.menuBarSymbol {
            customInput = name
        }
        isEnteringCustom.toggle()
        rejected = false
    }

    private func applyCustom() {
        if model.setMenuBarSymbol(from: customInput) {
            rejected = false
            isEnteringCustom = false
        } else {
            rejected = true
        }
    }

    /// The SF Symbols app if installed, otherwise Apple's download page.
    private func openSFSymbols() {
        if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.SFSymbols") {
            NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
        } else if let url = URL(string: "https://developer.apple.com/sf-symbols/") {
            NSWorkspace.shared.open(url)
        }
    }
}

#Preview {
    MenuBarIconPicker(model: .preview(.settings))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}
