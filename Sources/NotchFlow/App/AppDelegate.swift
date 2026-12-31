import AppKit
import Combine
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let notchState = NotchState()
    private var notchController: NotchWindowController?
    private var statusItem: NSStatusItem?
    private var cancellables = Set<AnyCancellable>()

    private var toggleVisibilityItem: NSMenuItem?
    private var hideInFullScreenItem: NSMenuItem?
    private var lyricsSingleLineItem: NSMenuItem?
    private var lyricsTwoLineItem: NSMenuItem?
    private var lyricsOffItem: NSMenuItem?
    private var hudToggleItem: NSMenuItem?
    private var ledToggleItem: NSMenuItem?
    private var hoverCalmItem: NSMenuItem?
    private var hoverBalancedItem: NSMenuItem?
    private var hoverFastItem: NSMenuItem?
    private var hoverClickOnlyItem: NSMenuItem?
    private var keepAwakeItem: NSMenuItem?
    private var launchAtLoginItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let controller = NotchWindowController(state: notchState)
        self.notchController = controller
        controller.show()

        setupMenuBarItem()
        bindMenuBarUpdates()

        // Briefly bloom the Dynamic Island on launch so the user gets immediate visual confirmation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
            self?.notchController?.bringToFrontAndExpand()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // Re-opening NotchFlow.app from Finder/Spotlight/Applications always reveals & blooms the island
        notchController?.bringToFrontAndExpand()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        notchState.utilitiesService.disableKeepAwake()
        notchState.monitorService.cleanupOverlays()
        notchState.screenTimeService.flushToDisk()
    }

    private func setupMenuBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "NotchFlow")
            button.image?.isTemplate = true
        }

        let menu = NSMenu()

        let openItem = NSMenuItem(title: "Expand / Collapse Island", action: #selector(toggleIslandExpanded), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let visibilityItem = NSMenuItem(title: "Hide Dynamic Island", action: #selector(toggleIslandVisibility), keyEquivalent: "")
        visibilityItem.target = self
        self.toggleVisibilityItem = visibilityItem
        menu.addItem(visibilityItem)

        let fullScreenItem = NSMenuItem(title: "Hide in Full Screen", action: #selector(toggleHideInFullScreen), keyEquivalent: "")
        fullScreenItem.target = self
        fullScreenItem.state = notchState.hideInFullScreen ? .on : .off
        self.hideInFullScreenItem = fullScreenItem
        menu.addItem(fullScreenItem)

        menu.addItem(.separator())

        // Always-On Dynamic Island Live Lyrics submenu
        let lyricsMenuItem = NSMenuItem(title: "Always-On Live Lyrics", action: nil, keyEquivalent: "")
        let lyricsSubmenu = NSMenu()

        let singleItem = NSMenuItem(title: "1-Line Dynamic Island Pill", action: #selector(setLyricsSingleLine), keyEquivalent: "")
        singleItem.target = self
        self.lyricsSingleLineItem = singleItem
        lyricsSubmenu.addItem(singleItem)

        let twoLineItem = NSMenuItem(title: "2-Line Karaoke Preview", action: #selector(setLyricsTwoLine), keyEquivalent: "")
        twoLineItem.target = self
        self.lyricsTwoLineItem = twoLineItem
        lyricsSubmenu.addItem(twoLineItem)

        let offItem = NSMenuItem(title: "Off (Only in Expanded View)", action: #selector(setLyricsOff), keyEquivalent: "")
        offItem.target = self
        self.lyricsOffItem = offItem
        lyricsSubmenu.addItem(offItem)

        lyricsMenuItem.submenu = lyricsSubmenu
        menu.addItem(lyricsMenuItem)

        // Hover Sensitivity submenu
        let hoverMenuItem = NSMenuItem(title: "Notch Hover Sensitivity", action: nil, keyEquivalent: "")
        let hoverSubmenu = NSMenu()

        let calmItem = NSMenuItem(title: HoverSensitivity.calm.rawValue, action: #selector(setHoverCalm), keyEquivalent: "")
        calmItem.target = self
        self.hoverCalmItem = calmItem
        hoverSubmenu.addItem(calmItem)

        let balancedItem = NSMenuItem(title: HoverSensitivity.balanced.rawValue, action: #selector(setHoverBalanced), keyEquivalent: "")
        balancedItem.target = self
        self.hoverBalancedItem = balancedItem
        hoverSubmenu.addItem(balancedItem)

        let fastItem = NSMenuItem(title: HoverSensitivity.fast.rawValue, action: #selector(setHoverFast), keyEquivalent: "")
        fastItem.target = self
        self.hoverFastItem = fastItem
        hoverSubmenu.addItem(fastItem)

        hoverSubmenu.addItem(.separator())

        let clickOnlyItem = NSMenuItem(title: HoverSensitivity.clickOnly.rawValue, action: #selector(setHoverClickOnly), keyEquivalent: "")
        clickOnlyItem.target = self
        self.hoverClickOnlyItem = clickOnlyItem
        hoverSubmenu.addItem(clickOnlyItem)

        hoverMenuItem.submenu = hoverSubmenu
        menu.addItem(hoverMenuItem)

        let hudItem = NSMenuItem(title: "Volume & Brightness Key HUD", action: #selector(toggleHardwareHUD), keyEquivalent: "")
        hudItem.target = self
        hudItem.state = notchState.hudService.isHardwareHUDEnabled ? .on : .off
        self.hudToggleItem = hudItem
        menu.addItem(hudItem)

        let ledItem = NSMenuItem(title: "Scrolling LED Status Banner", action: #selector(toggleLEDBanner), keyEquivalent: "")
        ledItem.target = self
        ledItem.state = notchState.ledService.isEnabled ? .on : .off
        self.ledToggleItem = ledItem
        menu.addItem(ledItem)

        menu.addItem(.separator())

        let awakeItem = NSMenuItem(title: "Keep Awake (Caffeine)", action: #selector(toggleKeepAwake), keyEquivalent: "")
        awakeItem.target = self
        awakeItem.state = notchState.utilitiesService.isKeepAwakeEnabled ? .on : .off
        self.keepAwakeItem = awakeItem
        menu.addItem(awakeItem)

        menu.addItem(.separator())

        let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
        self.launchAtLoginItem = loginItem
        menu.addItem(loginItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit NotchFlow", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        statusItem = item
        updateLyricsMenuChecks(notchState.liveLyricsStyle)
        updateHoverMenuChecks(notchState.hoverSensitivity)
    }

    private func bindMenuBarUpdates() {
        notchState.$isVisible
            .receive(on: DispatchQueue.main)
            .sink { [weak self] visible in
                self?.toggleVisibilityItem?.title = visible ? "Hide Dynamic Island" : "Show Dynamic Island"
            }
            .store(in: &cancellables)

        notchState.$hideInFullScreen
            .receive(on: DispatchQueue.main)
            .sink { [weak self] hideFS in
                self?.hideInFullScreenItem?.state = hideFS ? .on : .off
            }
            .store(in: &cancellables)

        notchState.$liveLyricsStyle
            .receive(on: DispatchQueue.main)
            .sink { [weak self] style in
                self?.updateLyricsMenuChecks(style)
            }
            .store(in: &cancellables)

        notchState.$hoverSensitivity
            .receive(on: DispatchQueue.main)
            .sink { [weak self] sensitivity in
                self?.updateHoverMenuChecks(sensitivity)
            }
            .store(in: &cancellables)

        notchState.hudService.$isHardwareHUDEnabled
            .receive(on: DispatchQueue.main)
            .sink { [weak self] enabled in
                self?.hudToggleItem?.state = enabled ? .on : .off
            }
            .store(in: &cancellables)

        notchState.ledService.$isEnabled
            .receive(on: DispatchQueue.main)
            .sink { [weak self] enabled in
                self?.ledToggleItem?.state = enabled ? .on : .off
            }
            .store(in: &cancellables)

        notchState.utilitiesService.$isKeepAwakeEnabled
            .receive(on: DispatchQueue.main)
            .sink { [weak self] enabled in
                self?.keepAwakeItem?.state = enabled ? .on : .off
            }
            .store(in: &cancellables)
    }

    private func updateLyricsMenuChecks(_ style: LiveLyricsStyle) {
        lyricsSingleLineItem?.state = (style == .singleLine) ? .on : .off
        lyricsTwoLineItem?.state = (style == .twoLineKaraoke) ? .on : .off
        lyricsOffItem?.state = (style == .off) ? .on : .off
    }

    private func updateHoverMenuChecks(_ sensitivity: HoverSensitivity) {
        hoverCalmItem?.state = (sensitivity == .calm) ? .on : .off
        hoverBalancedItem?.state = (sensitivity == .balanced) ? .on : .off
        hoverFastItem?.state = (sensitivity == .fast) ? .on : .off
        hoverClickOnlyItem?.state = (sensitivity == .clickOnly) ? .on : .off
    }

    @objc private func toggleIslandExpanded() {
        if !notchState.isVisible {
            notchState.isVisible = true
        }
        notchState.toggleExpanded()
    }

    @objc private func toggleIslandVisibility() {
        notchState.isVisible.toggle()
    }

    @objc private func toggleHideInFullScreen() {
        notchState.hideInFullScreen.toggle()
    }

    @objc private func setLyricsSingleLine() {
        notchState.liveLyricsStyle = .singleLine
    }

    @objc private func setLyricsTwoLine() {
        notchState.liveLyricsStyle = .twoLineKaraoke
    }

    @objc private func setLyricsOff() {
        notchState.liveLyricsStyle = .off
    }

    @objc private func setHoverCalm() {
        notchState.hoverSensitivity = .calm
    }

    @objc private func setHoverBalanced() {
        notchState.hoverSensitivity = .balanced
    }

    @objc private func setHoverFast() {
        notchState.hoverSensitivity = .fast
    }

    @objc private func setHoverClickOnly() {
        notchState.hoverSensitivity = .clickOnly
    }

    @objc private func toggleHardwareHUD() {
        notchState.hudService.isHardwareHUDEnabled.toggle()
    }

    @objc private func toggleLEDBanner() {
        notchState.ledService.isEnabled.toggle()
    }

    @objc private func toggleKeepAwake() {
        notchState.utilitiesService.toggleKeepAwake()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
                launchAtLoginItem?.state = .off
            } else {
                try SMAppService.mainApp.register()
                launchAtLoginItem?.state = .on
            }
        } catch {
            launchAtLoginItem?.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
