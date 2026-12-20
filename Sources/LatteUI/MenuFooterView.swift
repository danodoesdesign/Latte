import SwiftUI

/// The action rows at the bottom of the menu. The shortcuts only work while
/// the menu is open.
struct MenuFooterView: View {
    let model: DisplayControlModel

    var body: some View {
        VStack(spacing: 0) {
            Button(action: refresh) {
                HStack {
                    Text("Refresh")
                    Spacer()
                    Text("⌘R")
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .keyboardShortcut("r")

            Button(action: model.quit) {
                HStack {
                    Text("Quit Latte")
                    Spacer()
                    Text("⌘Q")
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .keyboardShortcut("q")
        }
        .buttonStyle(.menuRow)
    }

    private func refresh() {
        Task {
            await model.refresh()
        }
    }
}

#Preview {
    MenuFooterView(model: .preview(.connected))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}
