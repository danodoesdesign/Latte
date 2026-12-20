import ServiceManagement

/// The "open at login" registration, behind a protocol so tests do not touch
/// the real service.
protocol LoginItemManaging: Sendable {
    var isEnabled: Bool { get }
    func setEnabled(_ isEnabled: Bool) throws
}

struct SMAppServiceLoginItem: LoginItemManaging {
    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    func setEnabled(_ isEnabled: Bool) throws {
        if isEnabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
