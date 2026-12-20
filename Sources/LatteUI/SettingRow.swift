import SwiftUI

/// A setting with its title and description stacked on the left and a small
/// switch centred against them on the right. The whole label toggles it.
struct SettingRow: View {
    let title: Text
    var description: String?
    @Binding var isOn: Bool

    init(title: String, description: String? = nil, isOn: Binding<Bool>) {
        self.title = Text(verbatim: title)
        self.description = description
        _isOn = isOn
    }

    init(title: Text, description: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.description = description
        _isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                title
                if let description {
                    Text(description)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
    }
}

#Preview {
    @Previewable @State var isOn = true
    VStack(spacing: MenuTheme.Metrics.settingSpacing) {
        SettingRow(title: "Launch at login", isOn: $isOn)
        SettingRow(
            title: "Keep arrangement after rotation",
            description: "Restores the position you last chose for each orientation.", isOn: $isOn)
    }
    .frame(width: MenuTheme.Metrics.width)
    .padding()
}
