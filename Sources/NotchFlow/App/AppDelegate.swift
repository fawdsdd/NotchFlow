import AppKit
import Combine
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let notchState = NotchState()
    private var notchController: NotchWindowController?
    private var statusItem: NSStatusItem?
    private var cancellables = Set<AnyCancellable>()

    private var toggleVisibilityItem: NSMenuItem?
    private var lyricsSingleLineItem: NSMenuItem?
    private var lyricsTwoLineItem: NSMenuItem?
    private var lyricsOffItem: NSMenuItem?
    private var hudToggleItem: NSMenuItem?
    private var ledToggleItem: NSMenuItem?
    private var hoverExpandItem: NSMenuItem?
    private var keepAwakeItem: NSMenuItem?
    private var launchAtLoginItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let controller = NotchWindowController(state: notchState)
        self.notchController = controller
        controller.show()

        setupMenuBarItem()
        bindMenuBarUpdates()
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

        let hoverItem = NSMenuItem(title: "Expand on Hover", action: #selector(toggleExpandOnHover), keyEquivalent: "")
        hoverItem.target = self
        hoverItem.state = notchState.expandOnHover ? .on : .off
        self.hoverExpandItem = hoverItem
        menu.addItem(hoverItem)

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
    }

    private func bindMenuBarUpdates() {
        notchState.$isVisible
            .receive(on: DispatchQueue.main)
            .sink { [weak self] visible in
                self?.toggleVisibilityItem?.title = visible ? "Hide Dynamic Island" : "Show Dynamic Island"
            }
            .store(in: &cancellables)

        notchState.$liveLyricsStyle
            .receive(on: DispatchQueue.main)
            .sink { [weak self] style in
                self?.updateLyricsMenuChecks(style)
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

        notchState.$expandOnHover
            .receive(on: DispatchQueue.main)
            .sink { [weak self] enabled in
                self?.hoverExpandItem?.state = enabled ? .on : .off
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

    @objc private func toggleIslandExpanded() {
        if !notchState.isVisible {
            notchState.isVisible = true
        }
        notchState.toggleExpanded()
    }

    @objc private func toggleIslandVisibility() {
        notchState.isVisible.toggle()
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

    @objc private func toggleHardwareHUD() {
        notchState.hudService.isHardwareHUDEnabled.toggle()
    }

    @objc private func toggleLEDBanner() {
        notchState.ledService.isEnabled.toggle()
    }

    @objc private func toggleExpandOnHover() {
        notchState.expandOnHover.toggle()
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
