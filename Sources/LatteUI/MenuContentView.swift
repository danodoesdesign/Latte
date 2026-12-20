import LatteCore
import SwiftUI

public struct MenuContentView: View {
    @Bindable var model: DisplayControlModel
    var settingsInitiallyExpanded = false
    var initiallyExpandedModule: ControlModule?

    public init(
        model: DisplayControlModel,
        settingsInitiallyExpanded: Bool = false,
        initiallyExpandedModule: ControlModule? = nil
    ) {
        self.model = model
        self.settingsInitiallyExpanded = settingsInitiallyExpanded
        self.initiallyExpandedModule = initiallyExpandedModule
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: MenuTheme.Metrics.sectionSpacing) {
            DisplayStatusView(model: model)
                .padding(.horizontal, MenuTheme.Metrics.contentInset)
            if model.brightnessFollower.calibration != nil {
                // Calibrate display takes over everything under the header;
                // the normal sections return on their own when it is done.
                BrightnessCalibrationView(model: model)
                    .padding(.horizontal, MenuTheme.Metrics.contentInset)
                    .transition(.scale(scale: 0.6, anchor: .top).combined(with: .opacity))
            } else {
                Group {
                    BrightnessControlView(model: model)
                        .padding(.horizontal, MenuTheme.Metrics.contentInset)
                    MenuDivider()
                    ControlModulesView(model: model, initiallyExpandedModule: initiallyExpandedModule)
                        .padding(.horizontal, MenuTheme.Metrics.rowInset)
                    MenuDivider()
                    SettingsDisclosureView(model: model, initiallyExpanded: settingsInitiallyExpanded)
                        .padding(.horizontal, MenuTheme.Metrics.rowInset)
                    MenuDivider()
                    MenuFooterView(model: model)
                        .padding(.horizontal, MenuTheme.Metrics.rowInset)
                }
                .transition(.opacity)
            }
        }
        .padding(.vertical, MenuTheme.Metrics.verticalInset)
        .frame(width: MenuTheme.Metrics.width)
        .animation(MenuTheme.Motion.reveal, value: model.brightnessFollower.calibration != nil)
    }
}

#Preview("Connected") {
    MenuContentView(model: .preview(.connected))
}

#Preview("Arrangement tray") {
    MenuContentView(model: .preview(.tray), initiallyExpandedModule: .arrangement)
}

#Preview("Settings") {
    MenuContentView(model: .preview(.settings), settingsInitiallyExpanded: true)
}

#Preview("Matching, locked") {
    MenuContentView(model: .preview(.matchingLocked))
}
