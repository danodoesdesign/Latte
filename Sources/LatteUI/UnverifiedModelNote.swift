import AppKit
import SwiftUI

struct UnverifiedModelNote: View {
    let model: DisplayControlModel

    @State private var isPresented = false

    var body: some View {
        Button(action: { isPresented.toggle() }) {
            Image(systemName: "questionmark.circle")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("About this display's detection")
        .help("Latte has not been verified with this display. Click for details.")
        .popover(isPresented: $isPresented, arrowEdge: .trailing) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Is this right?")
                    .bold()
                Text(
                    "Check the name, brightness and rotation for this display. Its model has not been verified with Latte."
                )
                .fixedSize(horizontal: false, vertical: true)
                Text("Detected as “\(model.displayName)”, shown as “\(model.productName)”.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                Button("Close") { isPresented = false }
                    .controlSize(.small)
            }
            .padding(14)
            .frame(width: 300)
        }
    }
}

#Preview {
    HStack {
        Text("Espresso 15 Touch").bold()
        UnverifiedModelNote(model: .preview(.otherModel))
    }
    .padding()
}
