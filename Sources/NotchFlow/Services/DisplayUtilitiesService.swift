import AppKit
import Combine
import Darwin
import Foundation
import IOKit.pwr_mgt
import ObjectiveC

final class DisplayUtilitiesService: ObservableObject {
    @Published private(set) var isKeepAwakeEnabled: Bool = false
    @Published private(set) var isDarkModeEnabled: Bool = false
    @Published private(set) var isNightShiftEnabled: Bool = false
    @Published private(set) var isNightShiftAvailable: Bool = false

    private var sleepAssertionID: IOPMAssertionID = 0
    private var themeObserver: NSObjectProtocol?
    private var coreBrightnessHandle: UnsafeMutableRawPointer?
    private var blueLightClient: NSObject?

    private let scriptQueue = DispatchQueue(label: "com.fawdsdd.notchflow.utilities", qos: .userInitiated)

    init() {
        refreshDarkModeState()
        setupNightShiftClient()

        themeObserver = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshDarkModeState()
        }
    }

    deinit {
        disableKeepAwake()
        if let observer = themeObserver {
            DistributedNotificationCenter.default().removeObserver(observer)
        }
    }

    // MARK: - Keep Awake (Caffeine)

    func toggleKeepAwake() {
        if isKeepAwakeEnabled {
            disableKeepAwake()
        } else {
            enableKeepAwake()
        }
    }

    func enableKeepAwake() {
        guard !isKeepAwakeEnabled else { return }
        var id: IOPMAssertionID = 0
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "NotchFlow Keep Awake" as CFString,
            &id
        )
        if result == kIOReturnSuccess {
            sleepAssertionID = id
            isKeepAwakeEnabled = true
        }
    }

    func disableKeepAwake() {
        guard isKeepAwakeEnabled else { return }
        IOPMAssertionRelease(sleepAssertionID)
        sleepAssertionID = 0
        isKeepAwakeEnabled = false
    }

    // MARK: - Dark Mode

    func refreshDarkModeState() {
        let style = UserDefaults.standard.string(forKey: "AppleInterfaceStyle")
        isDarkModeEnabled = (style?.lowercased() == "dark")
    }

    func toggleDarkMode() {
        let nextState = !isDarkModeEnabled
        isDarkModeEnabled = nextState
        let target = nextState ? "true" : "false"

        scriptQueue.async { [weak self] in
            let script = """
            tell application "System Events"
                tell appearance preferences
                    set dark mode to \(target)
                end tell
            end tell
            """
            var errorDict: NSDictionary?
            if let appleScript = NSAppleScript(source: script) {
                appleScript.executeAndReturnError(&errorDict)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                self?.refreshDarkModeState()
            }
        }
    }

    // MARK: - Night Shift (CoreBrightness runtime bridge)

    private func setupNightShiftClient() {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_LAZY) else {
            isNightShiftAvailable = false
            return
        }
        coreBrightnessHandle = handle

        guard let clientClass = NSClassFromString("CBBlueLightClient") as? NSObject.Type else {
            isNightShiftAvailable = false
            return
        }

        let client = clientClass.init()
        blueLightClient = client
        isNightShiftAvailable = client.responds(to: NSSelectorFromString("setEnabled:"))
        refreshNightShiftState()
    }

    func refreshNightShiftState() {
        guard let client = blueLightClient else { return }
        let selector = NSSelectorFromString("getBlueLightStatus:")
        guard let method = class_getInstanceMethod(type(of: client), selector) else { return }
        let imp = method_getImplementation(method)

        typealias GetStatusFn = @convention(c) (AnyObject, Selector, UnsafeMutableRawPointer) -> Bool
        let fn = unsafeBitCast(imp, to: GetStatusFn.self)

        var buffer = [UInt8](repeating: 0, count: 64)
        let ok = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let ptr = raw.baseAddress else { return false }
            return fn(client, selector, ptr)
        }
        if ok {
            // Byte 1 in CBBlueLightStatus struct is `BOOL enabled`
            isNightShiftEnabled = (buffer[1] != 0)
        }
    }

    func toggleNightShift() {
        guard let client = blueLightClient else { return }
        let selector = NSSelectorFromString("setEnabled:")
        guard let method = class_getInstanceMethod(type(of: client), selector) else { return }
        let imp = method_getImplementation(method)

        typealias SetEnabledFn = @convention(c) (AnyObject, Selector, Bool) -> Bool
        let fn = unsafeBitCast(imp, to: SetEnabledFn.self)

        let next = !isNightShiftEnabled
        if fn(client, selector, next) {
            isNightShiftEnabled = next
        }
    }
}
