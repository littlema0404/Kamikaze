import AppKit
import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings

    @State private var launchesAtLogin = LaunchAtLogin.isEnabled
    @State private var launchAtLoginRequiresApproval = LaunchAtLogin.requiresApproval
    @State private var launchAtLoginError: String?

    var body: some View {
        Form {
            Section("Dock") {
                Toggle("只顯示正在執行的 app", isOn: $settings.showsOnlyRunningApplications)

                Toggle("顯示執行中圓點", isOn: $settings.showsRunningIndicator)
                    .disabled(settings.showsOnlyRunningApplications)
                Text(runningIndicatorHint)
                    .font(.callout)
                    .foregroundStyle(.secondary)

                LabeledContent("圖示大小") {
                    HStack {
                        Slider(value: $settings.iconSize, in: settings.iconSizeRange, step: 1)
                        Text("\(Int(settings.iconSize)) pt")
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }

                LabeledContent("App 間距") {
                    HStack {
                        Slider(value: $settings.itemSpacing, in: AppSettings.itemSpacingRange, step: 1)
                        Text("\(Int(settings.itemSpacing)) pt")
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }
            }

            Section("一般") {
                Toggle("在選單列顯示圖示", isOn: $settings.showsMenuBarIcon)
                if !settings.showsMenuBarIcon {
                    Text("從 Finder、Launchpad 或 Spotlight 再次打開 PonyBar 會顯示這個設定視窗。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Toggle("登入時自動開啟", isOn: launchAtLoginBinding)
                if launchAtLoginRequiresApproval {
                    HStack {
                        Text("需要在系統設定的登入項目中允許 PonyBar。")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Button("打開系統設定") { LaunchAtLogin.openSystemSettings() }
                    }
                }
                if let launchAtLoginError {
                    Text(launchAtLoginError)
                        .font(.callout)
                        .foregroundStyle(.red)
                }
                // 隱藏選單列圖示時，選單裡的「結束」也看不到，這裡留一個結束的地方。
                LabeledContent("結束 PonyBar") {
                    Button("結束") { NSApp.terminate(nil) }
                }
            }

            Section {
                TouchBarPreview(settings: settings)
                List {
                    ForEach(settings.widgetOrder) { widget in
                        WidgetRow(widget: widget, settings: settings)
                    }
                    .onMove { source, destination in
                        settings.widgetOrder.move(fromOffsets: source, toOffset: destination)
                    }
                }
                .listStyle(.plain)
                .scrollDisabled(true)
                .frame(height: CGFloat(settings.widgetOrder.count) * WidgetRow.listRowPitch)
                Text("上下拖動調整順序。Dock 會填滿剩下的空間，排在 Dock 前面的項目靠左、後面的靠右。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Touch Bar 項目")
            }

            Section("時間") {
                TextField("格式", text: $settings.clockFormat, prompt: Text(AppSettings.defaultClockFormat))
                    .disabled(!settings.showsClock)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    LabeledContent("預覽", value: clockPreview(for: context.date))
                }
                Text("例如：HH:mm、h:mm a、E M/d HH:mm（Fri 12/4 14:30）、EEEE（Friday）")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        // 視窗比內容矮時 Form 會自己捲動，所以只限制最小尺寸。
        .frame(minWidth: 440, minHeight: 360)
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchesAtLogin },
            set: { isEnabled in
                do {
                    try LaunchAtLogin.setEnabled(isEnabled)
                    launchAtLoginError = nil
                } catch {
                    launchAtLoginError = "無法變更登入項目：\(error.localizedDescription)"
                }
                launchesAtLogin = LaunchAtLogin.isEnabled
                launchAtLoginRequiresApproval = LaunchAtLogin.requiresApproval
            }
        )
    }

    private var runningIndicatorHint: String {
        if settings.showsOnlyRunningApplications {
            return "只顯示執行中的 app 時不畫圓點，圖示大小最大 30 pt。"
        }
        if settings.showsRunningIndicator {
            return "圓點占用底部空間，圖示大小最大 26 pt；關閉後可到 30 pt。"
        }
        return "圖示大小最大 30 pt。"
    }

    private func clockPreview(for date: Date) -> String {
        AppSettings.makeClockFormatter(format: settings.clockFormat).string(from: date)
    }
}

/// 設定視窗。PonyBar 沒有 Dock 圖示，打開時要主動把 app 帶到前景。
final class SettingsWindowController: NSWindowController {
    private static let frameAutosaveName = "PonyBarSettingsWindow"
    private static let defaultContentSize = NSSize(width: 480, height: 760)

    convenience init(settings: AppSettings) {
        let hostingController = NSHostingController(rootView: SettingsView(settings: settings))
        // 只讓 SwiftUI 決定最小尺寸，視窗大小交給使用者拖動。
        hostingController.sizingOptions = [.minSize]

        let window = NSWindow(contentViewController: hostingController)
        window.title = "PonyBar 設定"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(Self.defaultContentSize)
        // 記住使用者調整過的大小與位置；第一次打開時置中。
        if !window.setFrameUsingName(Self.frameAutosaveName) {
            window.center()
        }
        window.setFrameAutosaveName(Self.frameAutosaveName)
        self.init(window: window)
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }
}
