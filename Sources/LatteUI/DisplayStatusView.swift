import SwiftUI

/// The display's name and connection state, laid out like the display rows in
/// the system Display menu, with a spinner and activity text on the trailing
/// edge while the display is busy. Clicking the name reveals the panel's
/// technical EDID name until the pointer leaves it.
struct DisplayStatusView: View {
    let model: DisplayControlModel

    @State private var showsTechnicalName = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    if hasAlternateName {
                        Button(action: toggleName) {
                            Text(showsTechnicalName ? model.displayName : model.productName)
                                .bold()
                        }
                        .buttonStyle(.plain)
                        .help("Click to show the display's other name")
                        .accessibilityLabel(showsTechnicalName ? model.displayName : model.productName)
                        .accessibilityHint("Shows the display's other name")
                        .onHover { isHovering in
                            if !isHovering {
                                showsTechnicalName = false
                            }
                        }
                    } else {
                        Text(model.productName)
                            .bold()
                    }
                    if model.isUnverifiedModel {
                        UnverifiedModelNote(model: model)
                    }
                }

                Text(model.statusText)
                    .font(.subheadline)
                    .foregroundStyle(model.errorMessage == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.red))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .onDisappear { showsTechnicalName = false }
            .onChange(of: model.displayName) { showsTechnicalName = false }

            Spacer(minLength: 8)

            if model.isWorking, model.activity?.showsIndicator != false {
                VStack(alignment: .trailing, spacing: 1) {
                    ProgressView()
                        .controlSize(.small)
                        .frame(height: 16)
                        .accessibilityLabel("Updating display")
                    if let statusText = model.activity?.statusText {
                        Text(statusText)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                }
                .layoutPriority(1)
                .transition(.opacity)
            }
        }
        // Title plus one status line, so the busy indicator never changes the
        // header height and nothing below it shifts.
        .frame(minHeight: 34, alignment: .top)
        .animation(MenuTheme.Motion.quick, value: model.isWorking)
    }

    private var hasAlternateName: Bool {
        model.productName != model.displayName
    }

    private func toggleName() {
        showsTechnicalName.toggle()
    }
}

#Preview("Busy") {
    DisplayStatusView(model: .preview(.arranging))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}

#Preview("Error") {
    DisplayStatusView(model: .preview(.error))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}
