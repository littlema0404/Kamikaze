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
                Toggle("Show only running apps", isOn: $settings.showsOnlyRunningApplications)

                Toggle("Show running indicators", isOn: $settings.showsRunningIndicator)
                    .disabled(settings.showsOnlyRunningApplications)
                Text(runningIndicatorHint)
                    .font(.callout)
                    .foregroundStyle(.secondary)

                LabeledContent("Icon size") {
                    HStack {
                        Slider(value: $settings.iconSize, in: settings.iconSizeRange, step: 1)
                        Text("\(Int(settings.iconSize)) pt")
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }

                LabeledContent("App spacing") {
                    HStack {
                        Slider(value: $settings.itemSpacing, in: AppSettings.itemSpacingRange, step: 1)
                        Text("\(Int(settings.itemSpacing)) pt")
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }
            }

            Section("General") {
                Toggle("Show icon in menu bar", isOn: $settings.showsMenuBarIcon)
                if !settings.showsMenuBarIcon {
                    Text("Open Kamikaze again from Finder, Launchpad, or Spotlight to show this settings window.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Toggle("Launch at login", isOn: launchAtLoginBinding)
                if launchAtLoginRequiresApproval {
                    HStack {
                        Text("Allow Kamikaze in Login Items in System Settings.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Button("Open System Settings") { LaunchAtLogin.openSystemSettings() }
                    }
                }
                if let launchAtLoginError {
                    Text(launchAtLoginError)
                        .font(.callout)
                        .foregroundStyle(.red)
                }
                // 隱藏選單列圖示時，選單裡的「結束」也看不到，這裡留一個結束的地方。
                LabeledContent("Quit Kamikaze") {
                    Button("Quit") { NSApp.terminate(nil) }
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
                Text("Drag to reorder. The Dock fills the remaining space; items before it align left and items after it align right.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Touch Bar Items")
            }

            Section("Clock") {
                TextField("Format", text: $settings.clockFormat, prompt: Text(AppSettings.defaultClockFormat))
                    .disabled(!settings.showsClock)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    LabeledContent("Preview", value: clockPreview(for: context.date))
                }
                Text("Examples: HH:mm, h:mm a, E M/d HH:mm (Fri 12/4 14:30), EEEE (Friday)")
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
                    launchAtLoginError = String(localized: "Couldn't change login item: \(error.localizedDescription)")
                }
                launchesAtLogin = LaunchAtLogin.isEnabled
                launchAtLoginRequiresApproval = LaunchAtLogin.requiresApproval
            }
        )
    }

    private var runningIndicatorHint: String {
        if settings.showsOnlyRunningApplications {
            return String(localized: "Running indicators are hidden when showing only running apps. Icon size can go up to 30 pt.")
        }
        if settings.showsRunningIndicator {
            return String(localized: "Running indicators use the bottom of the bar, so icon size is limited to 26 pt. Turn them off to go up to 30 pt.")
        }
        return String(localized: "Icon size can go up to 30 pt.")
    }

    private func clockPreview(for date: Date) -> String {
        AppSettings.makeClockFormatter(format: settings.clockFormat).string(from: date)
    }
}

/// 設定視窗。Kamikaze 沒有 Dock 圖示，打開時要主動把 app 帶到前景。
final class SettingsWindowController: NSWindowController {
    private static let frameAutosaveName = "KamikazeSettingsWindow"
    private static let defaultContentSize = NSSize(width: 480, height: 760)

    convenience init(settings: AppSettings) {
        let hostingController = NSHostingController(rootView: SettingsView(settings: settings))
        // 只讓 SwiftUI 決定最小尺寸，視窗大小交給使用者拖動。
        hostingController.sizingOptions = [.minSize]

        let window = NSWindow(contentViewController: hostingController)
        window.title = String(localized: "Kamikaze Settings")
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
