import ServiceManagement

/// 登入時自動開啟。狀態存在系統的登入項目裡，使用者也可能在系統設定裡改掉，所以每次都向 SMAppService 查詢。
enum LaunchAtLogin {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// 已註冊但使用者還沒在「系統設定 → 一般 → 登入項目」允許。
    static var requiresApproval: Bool {
        SMAppService.mainApp.status == .requiresApproval
    }

    static func setEnabled(_ isEnabled: Bool) throws {
        if isEnabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    static func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
