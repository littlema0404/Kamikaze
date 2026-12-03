import AppKit
import Combine

/// 把 Dock 與亮度、音量、時間等控制項顯示在 Touch Bar 上，並依設定與系統狀態更新。
final class DockTouchBarController: NSObject {
    private static let trayIdentifier = NSTouchBarItem.Identifier("com.pony.PonyBar.tray")
    private static let dockIdentifier = NSTouchBarItem.Identifier("com.pony.PonyBar.dock")
    private static let brightnessButtonIdentifier = NSTouchBarItem.Identifier("com.pony.PonyBar.brightnessButton")
    private static let brightnessSliderIdentifier = NSTouchBarItem.Identifier("com.pony.PonyBar.brightnessSlider")
    private static let volumeButtonIdentifier = NSTouchBarItem.Identifier("com.pony.PonyBar.volumeButton")
    private static let volumeSliderIdentifier = NSTouchBarItem.Identifier("com.pony.PonyBar.volumeSlider")
    private static let muteIdentifier = NSTouchBarItem.Identifier("com.pony.PonyBar.mute")
    private static let clockIdentifier = NSTouchBarItem.Identifier("com.pony.PonyBar.clock")

    /// 圖示左右各留的空間（pt），格子寬度 = 圖示大小 + 這個值。
    private static let appItemHorizontalPadding: CGFloat = 12
    private static let separatorSize = NSSize(width: 13, height: 30)

    /// system modal touch bar 蓋住 Control Strip 時可用的寬度（pt）。
    private static let touchBarWidth: CGFloat = 1000
    /// Touch Bar 項目之間的系統間距（pt）。
    private static let touchBarItemSpacing: CGFloat = 16
    /// 展開的 slider 多久沒操作就自動收合（秒），和系統亮度、音量 slider 的行為一致。
    private static let collapseDelay: TimeInterval = 5
    /// 亮度、音量、靜音按鈕的寬度（pt）。Touch Bar 會把按鈕撐到比 fittingSize 寬，固定寬度才能準確算出 Dock 剩下的空間。
    private static let buttonWidth: CGFloat = 56
    /// 展開時膠囊 slider 的寬度（pt）。
    private static let sliderWidth: CGFloat = 200

    /// 點亮度或音量按鈕後，slider 在該按鈕右邊展開，Dock 讓出空間。
    private enum ExpandedControl {
        case brightness
        case volume
    }

    private let settings: AppSettings
    private var settingsSubscription: AnyCancellable?
    private var entries: [DockEntry] = []
    /// 目前 scrubber 畫出來的格子有沒有執行中圓點，設定改變但 entries 不變時也要重畫。
    private var showsRunningIndicator = true
    /// 目前 scrubber 畫出來的圖示大小，設定改變時要重畫。
    private var renderedIconSize = CGFloat(AppSettings.defaultIconSize)
    private var expandedControl: ExpandedControl?
    private var dockRefreshTimer: Timer?
    private var statusRefreshTimer: Timer?
    private var collapseTimer: Timer?
    private var clockFormatter = AppSettings.makeClockFormatter(format: AppSettings.defaultClockFormat)

    init(settings: AppSettings) {
        self.settings = settings
        super.init()
    }

    private var appItemSize: NSSize {
        NSSize(width: CGFloat(settings.iconSize) + Self.appItemHorizontalPadding, height: 30)
    }

    private lazy var scrubber: NSScrubber = {
        let scrubber = NSScrubber()
        scrubber.dataSource = self
        scrubber.delegate = self
        scrubber.mode = .free
        scrubber.selectionBackgroundStyle = nil
        scrubber.showsAdditionalContentIndicators = true
        scrubber.register(DockItemView.self, forItemIdentifier: DockItemView.identifier)
        scrubber.register(DockSeparatorView.self, forItemIdentifier: DockSeparatorView.identifier)
        scrubber.scrubberLayout = NSScrubberFlowLayout()
        return scrubber
    }()

    /// Touch Bar 放不下所有項目時會整個拿掉排在後面的項目，而不是壓縮 Dock，
    /// 所以 Dock 的寬度要自己算：內容多寬就多寬，但不能超過扣掉其他控制項後剩下的空間。
    private lazy var dockWidthConstraint: NSLayoutConstraint = {
        let constraint = scrubber.widthAnchor.constraint(equalToConstant: appItemSize.width)
        constraint.isActive = true
        return constraint
    }()

    private lazy var touchBar: NSTouchBar = {
        let touchBar = NSTouchBar()
        touchBar.delegate = self
        return touchBar
    }()

    /// Control Strip 上的按鈕，Dock 被關掉後點它可以重新叫出來。
    private lazy var trayItem: NSCustomTouchBarItem = {
        let item = NSCustomTouchBarItem(identifier: Self.trayIdentifier)
        item.view = NSButton(image: .ponyBarTemplate, target: self, action: #selector(presentFromControlStrip))
        return item
    }()

    private lazy var brightnessButton = makeSymbolButton("sun.max.fill", action: #selector(toggleBrightness))
    private lazy var volumeButton = makeSymbolButton("speaker.wave.2.fill", action: #selector(toggleVolume))
    private lazy var muteButton = makeSymbolButton("speaker.slash.fill", action: #selector(toggleMute))

    private lazy var brightnessSlider = PillSlider(
        symbolName: "sun.max.fill",
        width: Self.sliderWidth,
        target: self,
        action: #selector(brightnessSliderChanged)
    )

    private lazy var volumeSlider = PillSlider(
        symbolName: "speaker.wave.2.fill",
        width: Self.sliderWidth,
        target: self,
        action: #selector(volumeSliderChanged)
    )

    private lazy var clockLabel: NSTextField = {
        let label = NSTextField(labelWithString: "")
        label.font = .monospacedDigitSystemFont(ofSize: 15, weight: .regular)
        label.textColor = .white
        label.alignment = .center
        return label
    }()

    func start() {
        SystemTouchBar.addSystemTrayItem(trayItem)
        SystemTouchBar.setControlStripPresence(true, for: Self.trayIdentifier)
        SystemTouchBar.setShowsCloseBoxWhenFrontmost(true)

        observeWorkspace()
        applySettings()
        present()

        // receive(on:) 讓設定的新值寫入後才套用（objectWillChange 在值改變前送出）。
        settingsSubscription = settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.applySettings() }

        // Dock 的釘選項目變動沒有公開通知，定期比對 persistent-apps。
        dockRefreshTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            self?.reloadDock()
        }
        // 時間每秒更新；亮度、音量與靜音可能被鍵盤或其他 app 改掉，一併同步。
        statusRefreshTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.refreshStatusItems()
        }
    }

    func stop() {
        dockRefreshTimer?.invalidate()
        statusRefreshTimer?.invalidate()
        collapseTimer?.invalidate()
        settingsSubscription = nil
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        SystemTouchBar.dismiss(touchBar)
        SystemTouchBar.setControlStripPresence(false, for: Self.trayIdentifier)
        SystemTouchBar.removeSystemTrayItem(trayItem)
    }

    @discardableResult
    func present() -> Bool {
        SystemTouchBar.present(touchBar, trayIdentifier: Self.trayIdentifier, coversControlStrip: true)
    }

    @objc private func presentFromControlStrip() {
        present()
    }

    // MARK: - 設定與版面

    private func applySettings() {
        if let layout = scrubber.scrubberLayout as? NSScrubberFlowLayout,
           layout.itemSpacing != CGFloat(settings.itemSpacing) {
            layout.itemSpacing = CGFloat(settings.itemSpacing)
            layout.invalidateLayout()
        }

        clockFormatter = AppSettings.makeClockFormatter(format: settings.clockFormat)

        // 展開中的控制項被關掉時，直接回到 Dock。
        switch expandedControl {
        case .brightness where !showsBrightnessControl, .volume where !settings.showsVolumeControl:
            expandedControl = nil
        default:
            break
        }

        refreshStatusItems()
        reloadDock()
        updateItemIdentifiers()
    }

    private var showsBrightnessControl: Bool {
        settings.showsBrightnessControl && DisplayBrightness.isAvailable
    }

    /// 依使用者排的順序列出開著的項目；展開中的亮度或音量在按鈕右邊多一個 slider。
    /// Dock 後面插 flexibleSpace：排在 Dock 前面的項目靠左，後面的靠右。
    private var currentIdentifiers: [NSTouchBarItem.Identifier] {
        settings.widgetOrder.flatMap { widget -> [NSTouchBarItem.Identifier] in
            guard isDisplayed(widget) else { return [] }
            switch widget {
            case .dock:
                return [Self.dockIdentifier, .flexibleSpace]
            case .brightness:
                return expandedControl == .brightness
                    ? [Self.brightnessButtonIdentifier, Self.brightnessSliderIdentifier]
                    : [Self.brightnessButtonIdentifier]
            case .volume:
                return expandedControl == .volume
                    ? [Self.volumeButtonIdentifier, Self.volumeSliderIdentifier]
                    : [Self.volumeButtonIdentifier]
            case .mute:
                return [Self.muteIdentifier]
            case .clock:
                return [Self.clockIdentifier]
            }
        }
    }

    /// 亮度在沒有內建螢幕時即使開著也不顯示。
    private func isDisplayed(_ widget: TouchBarWidget) -> Bool {
        switch widget {
        case .brightness:
            showsBrightnessControl
        default:
            settings.isEnabled(widget)
        }
    }

    private func updateItemIdentifiers() {
        brightnessButton.bezelColor = expandedControl == .brightness ? .controlAccentColor : nil
        volumeButton.bezelColor = expandedControl == .volume ? .controlAccentColor : nil

        let identifiers = currentIdentifiers
        if touchBar.defaultItemIdentifiers != identifiers {
            touchBar.defaultItemIdentifiers = identifiers
        }
        updateDockWidth()
    }

    private func updateDockWidth() {
        let controlsWidth = currentIdentifiers.reduce(CGFloat(0)) { width, identifier in
            guard let controlWidth = controlWidth(for: identifier) else { return width }
            return width + controlWidth + Self.touchBarItemSpacing
        }
        let availableWidth = Self.touchBarWidth - controlsWidth

        let spacing = CGFloat(settings.itemSpacing)
        let contentWidth = entries.reduce(CGFloat(0)) { width, entry in
            switch entry {
            case .app:
                return width + appItemSize.width + spacing
            case .separator:
                return width + Self.separatorSize.width + spacing
            }
        }

        let dockWidth = max(min(contentWidth, availableWidth), appItemSize.width)
        if dockWidthConstraint.constant != dockWidth {
            dockWidthConstraint.constant = dockWidth
        }
    }

    private func controlWidth(for identifier: NSTouchBarItem.Identifier) -> CGFloat? {
        switch identifier {
        case Self.brightnessButtonIdentifier, Self.volumeButtonIdentifier, Self.muteIdentifier:
            return Self.buttonWidth
        case Self.clockIdentifier:
            return clockLabel.fittingSize.width
        case Self.brightnessSliderIdentifier:
            return brightnessSlider.intrinsicContentSize.width
        case Self.volumeSliderIdentifier:
            return volumeSlider.intrinsicContentSize.width
        default:
            return nil
        }
    }

    // MARK: - Dock

    private func observeWorkspace() {
        let notificationCenter = NSWorkspace.shared.notificationCenter
        for name in [
            NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.didHideApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification,
        ] {
            notificationCenter.addObserver(self, selector: #selector(workspaceDidChange), name: name, object: nil)
        }
    }

    @objc private func workspaceDidChange(_ notification: Notification) {
        reloadDock()
    }

    private func reloadDock() {
        let newEntries = DockItemProvider.currentEntries(
            showsOnlyRunningApplications: settings.showsOnlyRunningApplications
        )
        let newShowsRunningIndicator = settings.displaysRunningIndicator
        let newIconSize = CGFloat(settings.iconSize)
        if newEntries != entries || newShowsRunningIndicator != showsRunningIndicator || newIconSize != renderedIconSize {
            entries = newEntries
            showsRunningIndicator = newShowsRunningIndicator
            renderedIconSize = newIconSize
            scrubber.reloadData()
            updateDockWidth()
        }
    }

    private func open(_ item: DockItem) {
        let runningApplication = DockItemProvider.runningApplication(for: item)
        if let runningApplication, item.isActive {
            // 跟 Dock 不同：點已在前景的 app 會把它隱藏，方便用 Touch Bar 快速切換。
            runningApplication.hide()
        } else {
            // openApplication 對執行中的 app 會送 reopen 事件，沒有視窗時會開新視窗，行為和點 Dock 一樣。
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            NSWorkspace.shared.openApplication(at: item.url, configuration: configuration) { _, error in
                if let error {
                    NSLog("PonyBar: 無法開啟 \(item.url.path): \(error.localizedDescription)")
                }
            }
        }
    }

    // MARK: - 亮度、音量、時間

    private func makeSymbolButton(_ symbolName: String, action: Selector) -> NSButton {
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) ?? NSImage()
        let button = NSButton(image: image, target: self, action: action)
        button.widthAnchor.constraint(equalToConstant: Self.buttonWidth).isActive = true
        return button
    }

    @objc private func toggleBrightness() {
        toggle(.brightness)
    }

    @objc private func toggleVolume() {
        toggle(.volume)
    }

    private func collapseControl() {
        collapseTimer?.invalidate()
        expandedControl = nil
        updateItemIdentifiers()
    }

    /// 點同一個按鈕收合，點另一個按鈕直接換成另一個 slider。
    private func toggle(_ control: ExpandedControl) {
        if expandedControl == control {
            collapseControl()
        } else {
            expandedControl = control
            refreshStatusItems()
            updateItemIdentifiers()
            scheduleCollapse()
        }
    }

    private func scheduleCollapse() {
        collapseTimer?.invalidate()
        collapseTimer = Timer.scheduledTimer(withTimeInterval: Self.collapseDelay, repeats: false) { [weak self] _ in
            self?.collapseControl()
        }
    }

    @objc private func brightnessSliderChanged(_ sender: PillSlider) {
        DisplayBrightness.setBrightness(Float(sender.value))
        scheduleCollapse()
    }

    @objc private func volumeSliderChanged(_ sender: PillSlider) {
        SystemVolume.setVolume(Float(sender.value))
        refreshVolumeButtons()
        scheduleCollapse()
    }

    @objc private func toggleMute() {
        if let isMuted = SystemVolume.isMuted {
            SystemVolume.setMuted(!isMuted)
        }
        refreshVolumeButtons()
        if expandedControl != nil {
            scheduleCollapse()
        }
    }

    private func refreshStatusItems() {
        if settings.showsClock {
            clockLabel.stringValue = clockFormatter.string(from: Date())
        }
        if showsBrightnessControl, let brightness = DisplayBrightness.brightness {
            syncSlider(brightnessSlider, to: brightness)
        }
        if settings.showsVolumeControl, let volume = SystemVolume.volume {
            syncSlider(volumeSlider, to: volume)
        }
        if settings.showsVolumeControl || settings.showsMuteControl {
            refreshVolumeButtons()
        }
    }

    /// 音量按鈕與膠囊 slider 的圖示跟著音量大小變，靜音按鈕在靜音時亮起。
    private func refreshVolumeButtons() {
        let isMuted = SystemVolume.isMuted ?? false
        let volume = SystemVolume.volume ?? 0

        let volumeSymbolName: String
        if isMuted || volume == 0 {
            volumeSymbolName = "speaker.fill"
        } else if volume < 0.34 {
            volumeSymbolName = "speaker.wave.1.fill"
        } else if volume < 0.67 {
            volumeSymbolName = "speaker.wave.2.fill"
        } else {
            volumeSymbolName = "speaker.wave.3.fill"
        }
        volumeButton.image = NSImage(systemSymbolName: volumeSymbolName, accessibilityDescription: nil)
        volumeSlider.symbolName = isMuted ? "speaker.slash.fill" : volumeSymbolName

        muteButton.bezelColor = isMuted ? .systemRed : nil
    }

    /// 只有差距明顯時才更新，避免使用者拖動中被系統回報的值拉回去。
    private func syncSlider(_ slider: PillSlider, to value: Float) {
        if abs(slider.value - Double(value)) > 0.02 {
            slider.value = Double(value)
        }
    }
}

extension DockTouchBarController: NSTouchBarDelegate {
    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        switch identifier {
        case Self.dockIdentifier:
            return makeCustomItem(identifier, view: scrubber)
        case Self.brightnessButtonIdentifier:
            return makeCustomItem(identifier, view: brightnessButton)
        case Self.volumeButtonIdentifier:
            return makeCustomItem(identifier, view: volumeButton)
        case Self.muteIdentifier:
            return makeCustomItem(identifier, view: muteButton)
        case Self.brightnessSliderIdentifier:
            return makeCustomItem(identifier, view: brightnessSlider)
        case Self.volumeSliderIdentifier:
            return makeCustomItem(identifier, view: volumeSlider)
        case Self.clockIdentifier:
            return makeCustomItem(identifier, view: clockLabel)
        default:
            return nil
        }
    }

    private func makeCustomItem(_ identifier: NSTouchBarItem.Identifier, view: NSView) -> NSCustomTouchBarItem {
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = view
        return item
    }
}

extension DockTouchBarController: NSScrubberDataSource, NSScrubberDelegate, NSScrubberFlowLayoutDelegate {
    func numberOfItems(for scrubber: NSScrubber) -> Int {
        entries.count
    }

    func scrubber(_ scrubber: NSScrubber, viewForItemAt index: Int) -> NSScrubberItemView {
        switch entries[index] {
        case .app(let item):
            let view = scrubber.makeItem(withIdentifier: DockItemView.identifier, owner: nil) as! DockItemView
            view.configure(with: item, showsRunningIndicator: showsRunningIndicator, iconSize: renderedIconSize)
            return view
        case .separator:
            return scrubber.makeItem(withIdentifier: DockSeparatorView.identifier, owner: nil)!
        }
    }

    func scrubber(_ scrubber: NSScrubber, layout: NSScrubberFlowLayout, sizeForItemAt itemIndex: Int) -> NSSize {
        switch entries[itemIndex] {
        case .app:
            return appItemSize
        case .separator:
            return Self.separatorSize
        }
    }

    func scrubber(_ scrubber: NSScrubber, didSelectItemAt selectedIndex: Int) {
        // 清掉選取狀態，同一個圖示才能連點。
        scrubber.selectedIndex = -1
        guard entries.indices.contains(selectedIndex), case .app(let item) = entries[selectedIndex] else { return }
        open(item)
    }
}
