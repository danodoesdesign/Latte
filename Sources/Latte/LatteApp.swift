import LatteUI
import SwiftUI

@main
@MainActor
struct LatteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = DisplayControlModel.shared

    var body: some Scene {
        MenuBarExtra(isInserted: isInserted) {
            MenuContentView(model: model)
        } label: {
            Label {
                Text(AppIdentity.name)
            } icon: {
                model.statusSymbol.image
            }
        }
        .menuBarExtraStyle(.window)
    }

    /// Visibility follows the model's "only while connected" setting. macOS sets
    /// the binding to `false` when the user drags the item out of the menu bar.
    private var isInserted: Binding<Bool> {
        Binding(
            get: { model.isMenuBarItemVisible },
            set: { isInserted in
                if !isInserted, model.isMenuBarItemVisible {
                    model.menuBarItemWasRemoved()
                }
            }
        )
    }
}
