import AppKit
import Combine
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let notchState = NotchState()
    private var notchController: NotchWindowController?
    private var statusItem: NSStatusItem?
    private var cancellables = Set<AnyCancellable>()

    private var toggleVisibilityItem: NSMenuItem?
    private var liveLyricsItem: NSMenuItem?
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

        let lyricsItem = NSMenuItem(title: "Live Lyrics Under Notch", action: #selector(toggleLiveLyrics), keyEquivalent: "")
        lyricsItem.target = self
        lyricsItem.state = notchState.showCompactLyricsTicker ? .on : .off
        self.liveLyricsItem = lyricsItem
        menu.addItem(lyricsItem)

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
    }

    private func bindMenuBarUpdates() {
        notchState.$isVisible
            .receive(on: DispatchQueue.main)
            .sink { [weak self] visible in
                self?.toggleVisibilityItem?.title = visible ? "Hide Dynamic Island" : "Show Dynamic Island"
            }
            .store(in: &cancellables)

        notchState.$showCompactLyricsTicker
            .receive(on: DispatchQueue.main)
            .sink { [weak self] enabled in
                self?.liveLyricsItem?.state = enabled ? .on : .off
            }
            .store(in: &cancellables)

        notchState.utilitiesService.$isKeepAwakeEnabled
            .receive(on: DispatchQueue.main)
            .sink { [weak self] enabled in
                self?.keepAwakeItem?.state = enabled ? .on : .off
            }
            .store(in: &cancellables)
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

    @objc private func toggleLiveLyrics() {
        notchState.showCompactLyricsTicker.toggle()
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
