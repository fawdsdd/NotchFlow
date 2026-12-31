import AppKit
import Combine
import SwiftUI

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class NotchWindowController: NSObject {
    let state: NotchState
    private var panel: NotchPanel!
    private var hostingView: FirstMouseHostingView<NotchContainerView>!
    private var cancellables = Set<AnyCancellable>()

    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    private var spaceObserver: NSObjectProtocol?
    private var appActivateObserver: NSObjectProtocol?
    private var fullScreenTimer: Timer?

    private var hoverExpandWorkItem: DispatchWorkItem?
    private var hoverCollapseWorkItem: DispatchWorkItem?
    private var shrinkFrameWorkItem: DispatchWorkItem?
    private var isHiddenForBorderlessFullScreen: Bool = false

    private var shouldSuppressForFullScreen: Bool {
        guard state.hideInFullScreen else { return false }
        return isHiddenForBorderlessFullScreen
    }

    init(state: NotchState) {
        self.state = state
        super.init()
        setupPanel()
        observeState()
        setupMouseMonitors()
        setupFullScreenObservers()

        state.onWillExpand = { [weak self] in
            self?.prepareExpandedFrameImmediately()
        }

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.updateGeometryAndFrame(animated: false)
            self?.evaluateFullScreenVisibility()
        }
    }

    deinit {
        fullScreenTimer?.invalidate()
        if let monitor = globalMouseMonitor {
            NSEvent.removeMonitor(monitor)
        }
        if let monitor = localMouseMonitor {
            NSEvent.removeMonitor(monitor)
        }
        if let observer = screenObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = spaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        if let observer = appActivateObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }

    func show() {
        applyCollectionBehavior()
        updateGeometryAndFrame(animated: false)
        isHiddenForBorderlessFullScreen = false
        panel.orderFrontRegardless()
        evaluateFullScreenVisibility()
    }

    func bringToFrontAndExpand() {
        state.isVisible = true
        isHiddenForBorderlessFullScreen = false
        applyCollectionBehavior()
        updateGeometryAndFrame(animated: false)
        panel.orderFrontRegardless()
        state.expand()
    }

    func hide() {
        panel.orderOut(nil)
    }

    private func setupPanel() {
        let initialRect = NSRect(x: 0, y: 0, width: 320, height: 48)
        let panel = NotchPanel(
            contentRect: initialRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.acceptsMouseMovedEvents = true
        panel.registerForDraggedTypes([.fileURL, .URL, .string, .png, .tiff])

        let rootView = NotchContainerView(state: state)
        let hosting = FirstMouseHostingView(rootView: rootView)
        hosting.frame = initialRect
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting

        self.panel = panel
        self.hostingView = hosting
        applyCollectionBehavior()
    }

    private func applyCollectionBehavior() {
        if state.hideInFullScreen {
            // Omitting .fullScreenAuxiliary keeps the notch natively hidden on all macOS Full-Screen Spaces
            panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        } else {
            panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        }
    }

    private func setupFullScreenObservers() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        spaceObserver = wsCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.evaluateFullScreenVisibility()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.evaluateFullScreenVisibility()
            }
        }

        appActivateObserver = wsCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.evaluateFullScreenVisibility()
        }

        fullScreenTimer = Timer.scheduledTimer(withTimeInterval: 0.9, repeats: true) { [weak self] _ in
            self?.evaluateFullScreenVisibility()
        }
    }

    private func evaluateFullScreenVisibility() {
        guard state.isVisible else { return }

        if !state.hideInFullScreen {
            if isHiddenForBorderlessFullScreen || !panel.isVisible {
                isHiddenForBorderlessFullScreen = false
                updateGeometryAndFrame(animated: false)
                panel.orderFrontRegardless()
            }
            return
        }

        // Check whether the active frontmost regular app owns a full-screen window covering the display
        guard let screen = targetScreen() else { return }
        let borderlessFS = hasBorderlessFullScreenWindow(on: screen)

        if borderlessFS {
            if !isHiddenForBorderlessFullScreen {
                isHiddenForBorderlessFullScreen = true
                hoverExpandWorkItem?.cancel()
                hoverExpandWorkItem = nil
                if state.isExpanded {
                    state.collapse(force: true)
                }
                panel.orderOut(nil)
            }
        } else if isHiddenForBorderlessFullScreen {
            isHiddenForBorderlessFullScreen = false
            updateGeometryAndFrame(animated: false)
            panel.orderFrontRegardless()
        } else if !panel.isVisible {
            updateGeometryAndFrame(animated: false)
            panel.orderFrontRegardless()
        }
    }

    private func hasBorderlessFullScreenWindow(on screen: NSScreen) -> Bool {
        // Only a regular foreground user app (never WallpaperAgent, WindowManager, Dock, Finder,
        // ControlCenter, Spotlight, or background utility overlays in any system language) can own
        // an active borderless full-screen video or game window.
        guard let frontApp = NSWorkspace.shared.frontmostApplication,
              frontApp.activationPolicy == .regular else {
            return false
        }

        let myPID = ProcessInfo.processInfo.processIdentifier
        let frontPID = frontApp.processIdentifier
        if frontPID == myPID || frontApp.bundleIdentifier == "com.apple.finder" {
            return false
        }

        guard let windowList = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return false
        }

        let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        let screenQuartzRect = CGRect(
            x: screen.frame.origin.x,
            y: primaryHeight - screen.frame.maxY,
            width: screen.frame.width,
            height: screen.frame.height
        )

        for info in windowList {
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid == frontPID else {
                continue
            }
            if let isOnscreen = info[kCGWindowIsOnscreen as String] as? Bool, !isOnscreen {
                continue
            }
            let layer = info[kCGWindowLayer as String] as? Int ?? 0
            guard layer >= 0 && layer <= 25 else { continue }

            if let alpha = info[kCGWindowAlpha as String] as? Double, alpha < 0.95 {
                continue
            }
            guard let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else {
                continue
            }

            // A normal maximized window starts below the macOS menu bar (minY > screenQuartzRect.minY + 20).
            // Only a true borderless full-screen video/game covers the entire display including the menu bar.
            let coversWidth = rect.width >= screenQuartzRect.width - 2
            let coversHeight = rect.height >= screenQuartzRect.height - 2
            let alignedOrigin = abs(rect.minX - screenQuartzRect.minX) <= 2 &&
                                abs(rect.minY - screenQuartzRect.minY) <= 2
            if coversWidth && coversHeight && alignedOrigin {
                return true
            }
        }
        return false
    }

    private func observeState() {
        state.$isExpanded
            .receive(on: DispatchQueue.main)
            .sink { [weak self] expanded in
                self?.handleExpansionChange(expanded)
            }
            .store(in: &cancellables)

        state.$hideInFullScreen
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.applyCollectionBehavior()
                self?.evaluateFullScreenVisibility()
            }
            .store(in: &cancellables)

        state.$liveLyricsStyle
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.scheduleCompactResizeIfNeeded()
            }
            .store(in: &cancellables)

        state.lyricsService.$activeLineIndex
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.scheduleCompactResizeIfNeeded()
            }
            .store(in: &cancellables)

        state.lyricsService.$status
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.scheduleCompactResizeIfNeeded()
            }
            .store(in: &cancellables)

        state.musicService.$track
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.scheduleCompactResizeIfNeeded()
            }
            .store(in: &cancellables)

        state.universalMediaService.$externalMedia
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.scheduleCompactResizeIfNeeded()
            }
            .store(in: &cancellables)

        state.hudService.$activeHUD
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.scheduleCompactResizeIfNeeded()
            }
            .store(in: &cancellables)

        state.ledService.$isEnabled
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.scheduleCompactResizeIfNeeded()
            }
            .store(in: &cancellables)

        state.timerService.$timers
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.scheduleCompactResizeIfNeeded()
            }
            .store(in: &cancellables)

        state.timerService.$events
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.scheduleCompactResizeIfNeeded()
            }
            .store(in: &cancellables)

        state.marketService.$items
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.scheduleCompactResizeIfNeeded()
            }
            .store(in: &cancellables)

        state.$isVisible
            .receive(on: DispatchQueue.main)
            .sink { [weak self] visible in
                if visible {
                    self?.show()
                } else {
                    self?.hide()
                }
            }
            .store(in: &cancellables)
    }

    private func prepareExpandedFrameImmediately() {
        shrinkFrameWorkItem?.cancel()
        shrinkFrameWorkItem = nil
        guard !shouldSuppressForFullScreen, let screen = targetScreen() else { return }

        let targetSize = CGSize(
            width: state.expandedSize.width + 40,
            height: state.expandedSize.height + 28
        )
        let originX = screen.frame.midX - (targetSize.width / 2.0)
        let originY = screen.frame.maxY - targetSize.height
        let newFrame = NSRect(x: originX, y: originY, width: targetSize.width, height: targetSize.height)

        if abs(panel.frame.width - newFrame.width) > 0.5 || abs(panel.frame.height - newFrame.height) > 0.5 {
            panel.setFrame(newFrame, display: false, animate: false)
        }
        panel.orderFrontRegardless()
    }

    private func handleExpansionChange(_ expanded: Bool) {
        shrinkFrameWorkItem?.cancel()

        if expanded {
            guard !shouldSuppressForFullScreen else {
                state.collapse(force: true)
                return
            }
            prepareExpandedFrameImmediately()
        } else {
            // Wait for SwiftUI collapse spring before shrinking the hit-test frame
            let workItem = DispatchWorkItem { [weak self] in
                guard let self = self, !self.state.isExpanded else { return }
                self.updateGeometryAndFrame(animated: false)
            }
            shrinkFrameWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.38, execute: workItem)
        }
    }

    private func scheduleCompactResizeIfNeeded() {
        guard !state.isExpanded, !shouldSuppressForFullScreen else { return }
        updateGeometryAndFrame(animated: false)
    }

    private func targetScreen() -> NSScreen? {
        // Prefer the built-in MacBook Pro display with a physical notch if connected
        if let notched = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) {
            return notched
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    private func updateGeometryAndFrame(animated: Bool) {
        guard let screen = targetScreen() else { return }

        var notchW: CGFloat = 196
        var notchH: CGFloat = 32
        var hasNotch = false

        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            let computedWidth = screen.frame.width - left.width - right.width
            if computedWidth > 80 {
                notchW = computedWidth
                notchH = max(left.height, right.height, screen.safeAreaInsets.top, 30)
                hasNotch = true
            }
        } else if screen.safeAreaInsets.top > 0 {
            notchH = screen.safeAreaInsets.top
            hasNotch = true
        }

        if abs(state.notchWidth - notchW) > 0.5 { state.notchWidth = notchW }
        if abs(state.notchHeight - notchH) > 0.5 { state.notchHeight = notchH }
        if state.hasPhysicalNotch != hasNotch { state.hasPhysicalNotch = hasNotch }

        let targetSize: CGSize
        if state.isExpanded {
            targetSize = CGSize(
                width: state.expandedSize.width + 40,
                height: state.expandedSize.height + 28
            )
        } else {
            targetSize = CGSize(
                width: state.compactSize.width + 42,
                height: state.compactSize.height + 20
            )
        }

        let originX = screen.frame.midX - (targetSize.width / 2.0)
        let originY = screen.frame.maxY - targetSize.height
        let newFrame = NSRect(x: originX, y: originY, width: targetSize.width, height: targetSize.height)

        panel.setFrame(newFrame, display: true, animate: animated)
    }

    // MARK: - Smart Hover & Drag-to-Notch Detection

    private func setupMouseMonitors() {
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            DispatchQueue.main.async {
                self?.handlePointerEvent(event)
            }
        }

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handlePointerEvent(event)
            return event
        }
    }

    private var hoverCooldownUntil: Date = .distantPast
    private var hoverAnchorPoint: NSPoint?

    private func handlePointerEvent(_ event: NSEvent) {
        guard state.isVisible, !shouldSuppressForFullScreen, let screen = targetScreen() else { return }
        let mouseLocation = NSEvent.mouseLocation
        let isDragging = (event.type == .leftMouseDragged)

        if state.isExpanded {
            // Check if pointer is still inside the expanded island bounds (with a comfortable margin)
            let expandedWidth = state.expandedSize.width + 24
            let expandedHeight = state.expandedSize.height + 18
            let expandedRect = NSRect(
                x: screen.frame.midX - expandedWidth / 2.0,
                y: screen.frame.maxY - expandedHeight,
                width: expandedWidth,
                height: expandedHeight
            )

            if expandedRect.contains(mouseLocation) || isDragging {
                hoverCollapseWorkItem?.cancel()
                hoverCollapseWorkItem = nil
            } else if !state.isPinnedOpen {
                scheduleCollapse()
            }
        } else {
            let triggerRect = notchTriggerRect(on: screen, isDragging: isDragging)

            if triggerRect.contains(mouseLocation) {
                if !state.isHoverPeeking && Date() >= hoverCooldownUntil {
                    withAnimation(NotchSpring.magneticPeek) {
                        state.isHoverPeeking = true
                    }
                }

                if isDragging && dragPasteboardHasDroppableContent() {
                    hoverExpandWorkItem?.cancel()
                    hoverExpandWorkItem = nil
                    hoverAnchorPoint = nil
                    state.isDragTargeted = true
                    state.expand(tab: .shelf)
                } else if let dwell = state.hoverSensitivity.dwellSeconds, Date() >= hoverCooldownUntil {
                    // Only restart dwell if the pointer is actively sweeping across (> 48pt travel),
                    // not for natural small trackpad drift while aiming at the notch.
                    if let anchor = hoverAnchorPoint {
                        let dist = hypot(mouseLocation.x - anchor.x, mouseLocation.y - anchor.y)
                        if dist > 48 {
                            hoverExpandWorkItem?.cancel()
                            hoverExpandWorkItem = nil
                            hoverAnchorPoint = mouseLocation
                        }
                    } else {
                        hoverAnchorPoint = mouseLocation
                    }
                    scheduleHoverExpand(dwell: dwell, screen: screen)
                }
            } else {
                hoverExpandWorkItem?.cancel()
                hoverExpandWorkItem = nil
                hoverAnchorPoint = nil
                if state.isHoverPeeking {
                    withAnimation(NotchSpring.magneticPeek) {
                        state.isHoverPeeking = false
                    }
                }
            }
        }
    }

    private func notchTriggerRect(on screen: NSScreen, isDragging: Bool) -> NSRect {
        let triggerWidth = isDragging
            ? max(state.notchWidth + 160, 360)
            : max(state.notchWidth + 76, 280)
        let triggerHeight = isDragging
            ? max(state.notchHeight + 48, 80)
            : max(state.notchHeight + 10, 42)
        return NSRect(
            x: screen.frame.midX - triggerWidth / 2.0,
            y: screen.frame.maxY - triggerHeight,
            width: triggerWidth,
            height: triggerHeight
        )
    }

    private func dragPasteboardHasDroppableContent() -> Bool {
        let dragPB = NSPasteboard(name: .drag)
        guard let types = dragPB.types else { return false }
        let supported: Set<NSPasteboard.PasteboardType> = [
            .fileURL, .URL, .png, .tiff, .string
        ]
        return !supported.isDisjoint(with: Set(types))
    }

    private func scheduleHoverExpand(dwell: TimeInterval, screen: NSScreen) {
        guard hoverExpandWorkItem == nil else { return }
        let item = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.hoverExpandWorkItem = nil
            self.hoverAnchorPoint = nil
            guard !self.state.isExpanded, !self.shouldSuppressForFullScreen, Date() >= self.hoverCooldownUntil else { return }
            // Re-verify the pointer is still inside the notch trigger rect
            let currentPos = NSEvent.mouseLocation
            let rect = self.notchTriggerRect(on: screen, isDragging: false)
            guard rect.contains(currentPos) else { return }
            self.state.expand()
        }
        hoverExpandWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + dwell, execute: item)
    }

    private func scheduleCollapse() {
        guard hoverCollapseWorkItem == nil else { return }
        let item = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.hoverCollapseWorkItem = nil
            guard self.state.isExpanded, !self.state.isPinnedOpen else { return }
            self.hoverCooldownUntil = Date().addingTimeInterval(0.35)
            self.state.collapse()
        }
        hoverCollapseWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.42, execute: item)
    }
}
