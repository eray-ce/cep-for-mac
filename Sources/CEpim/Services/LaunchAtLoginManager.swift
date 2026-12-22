import Foundation
import ServiceManagement

/// macOS 13+ yerel SMAppService API'si ile CEpim'in Mac açılışında otomatik başlamasını yönetir.
final class LaunchAtLoginManager {
    static let shared = LaunchAtLoginManager()
    private init() {}

    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    @discardableResult
    func setEnabled(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            return true
        } catch {
            NSLog("CEpim: Otomatik başlatma güncellenemedi: %@", error.localizedDescription)
            return false
        }
    }
}
