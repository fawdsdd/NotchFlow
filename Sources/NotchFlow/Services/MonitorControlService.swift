import AppKit
import AudioToolbox
import Combine
import CoreAudio
import CoreGraphics
import Darwin
import Foundation
import IOKit

// MARK: - Dynamic C Function Types for macOS Display APIs

private typealias CoreDisplayGetBrightnessFn = @convention(c) (CGDirectDisplayID) -> Double
private typealias CoreDisplaySetBrightnessFn = @convention(c) (CGDirectDisplayID, Double) -> Void
private typealias DisplayServicesGetBrightnessFn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
private typealias DisplayServicesSetBrightnessFn = @convention(c) (CGDirectDisplayID, Float) -> Int32

#if arch(arm64)
private typealias IOAVServiceCreateWithServiceFn = @convention(c) (CFAllocator?, io_service_t) -> Unmanaged<CFTypeRef>?
private typealias IOAVServiceWriteI2CFn = @convention(c) (CFTypeRef, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> IOReturn
#endif

final class MonitorControlService: ObservableObject {
    @Published private(set) var displays: [DisplayDevice] = []
    @Published var systemVolume: Double = 0.5
    @Published var isMuted: Bool = false

    private var coreDisplayHandle: UnsafeMutableRawPointer?
    private var displayServicesHandle: UnsafeMutableRawPointer?
    private var getCoreDisplayBrightness: CoreDisplayGetBrightnessFn?
    private var setCoreDisplayBrightness: CoreDisplaySetBrightnessFn?
    private var getDisplayServicesBrightness: DisplayServicesGetBrightnessFn?
    private var setDisplayServicesBrightness: DisplayServicesSetBrightnessFn?

    #if arch(arm64)
    private var ioKitHandle: UnsafeMutableRawPointer?
    private var avServiceCreateWithService: IOAVServiceCreateWithServiceFn?
    private var avServiceWriteI2C: IOAVServiceWriteI2CFn?
    private var ddcServices: [CGDirectDisplayID: CFTypeRef] = [:]
    #endif

    private let ddcQueue = DispatchQueue(label: "com.fawdsdd.notchflow.ddc", qos: .userInitiated)
    private var dimmingOverlays: [CGDirectDisplayID: NSWindow] = [:]
    private var screenObserver: NSObjectProtocol?

    init() {
        loadPrivateDisplaySymbols()
        refreshDisplays()
        refreshSystemAudio()

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshDisplays()
        }
    }

    deinit {
        if let observer = screenObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        removeAllDimmingOverlays()
    }

    func cleanupOverlays() {
        removeAllDimmingOverlays()
    }

    private func loadPrivateDisplaySymbols() {
        if let handle = dlopen("/System/Library/Frameworks/CoreDisplay.framework/CoreDisplay", RTLD_LAZY) {
            coreDisplayHandle = handle
            if let sym = dlsym(handle, "CoreDisplay_Display_GetUserBrightness") {
                getCoreDisplayBrightness = unsafeBitCast(sym, to: CoreDisplayGetBrightnessFn.self)
            }
            if let sym = dlsym(handle, "CoreDisplay_Display_SetUserBrightness") {
                setCoreDisplayBrightness = unsafeBitCast(sym, to: CoreDisplaySetBrightnessFn.self)
            }
        }

        if let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY) {
            displayServicesHandle = handle
            if let sym = dlsym(handle, "DisplayServicesGetBrightness") {
                getDisplayServicesBrightness = unsafeBitCast(sym, to: DisplayServicesGetBrightnessFn.self)
            }
            if let sym = dlsym(handle, "DisplayServicesSetBrightness") {
                setDisplayServicesBrightness = unsafeBitCast(sym, to: DisplayServicesSetBrightnessFn.self)
            }
        }

        #if arch(arm64)
        if let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY) {
            ioKitHandle = handle
            if let sym = dlsym(handle, "IOAVServiceCreateWithService") {
                avServiceCreateWithService = unsafeBitCast(sym, to: IOAVServiceCreateWithServiceFn.self)
            }
            if let sym = dlsym(handle, "IOAVServiceWriteI2C") {
                avServiceWriteI2C = unsafeBitCast(sym, to: IOAVServiceWriteI2CFn.self)
            }
        }
        #endif
    }

    func refreshDisplays() {
        var displayCount: UInt32 = 0
        CGGetOnlineDisplayList(0, nil, &displayCount)
        guard displayCount > 0 else { return }

        var displayIDs = [CGDirectDisplayID](repeating: 0, count: Int(displayCount))
        CGGetOnlineDisplayList(displayCount, &displayIDs, &displayCount)

        let existingMap = Dictionary(uniqueKeysWithValues: displays.map { ($0.id, $0) })

        #if arch(arm64)
        let availableAVServices = discoverExternalAVServices()
        var avServiceCursor = 0
        ddcServices.removeAll()
        #endif

        var discovered: [DisplayDevice] = []

        for displayID in displayIDs {
            let isBuiltIn = CGDisplayIsBuiltin(displayID) != 0
            let name = displayName(for: displayID, isBuiltIn: isBuiltIn)

            if isBuiltIn {
                let current = readBuiltInBrightness(displayID) ?? existingMap[displayID]?.brightness ?? 0.75
                discovered.append(
                    DisplayDevice(
                        id: displayID,
                        name: name,
                        isBuiltIn: true,
                        brightness: current,
                        mode: .nativeBuiltIn,
                        supportsDDC: false
                    )
                )
            } else {
                var supportsDDC = false
                #if arch(arm64)
                if avServiceCursor < availableAVServices.count {
                    ddcServices[displayID] = availableAVServices[avServiceCursor]
                    avServiceCursor += 1
                    supportsDDC = true
                }
                #endif

                let previous = existingMap[displayID]
                let mode: BrightnessControlMode = {
                    if let prev = previous {
                        if prev.mode == .hardwareDDC && supportsDDC { return .hardwareDDC }
                        return .softwareDimming
                    }
                    return supportsDDC ? .hardwareDDC : .softwareDimming
                }()

                let brightness = previous?.brightness ?? 1.0
                discovered.append(
                    DisplayDevice(
                        id: displayID,
                        name: name,
                        isBuiltIn: false,
                        brightness: brightness,
                        mode: mode,
                        supportsDDC: supportsDDC
                    )
                )
            }
        }

        // Sort built-in first
        discovered.sort { lhs, rhs in
            if lhs.isBuiltIn != rhs.isBuiltIn { return lhs.isBuiltIn }
            return lhs.name < rhs.name
        }

        // Clean up dimming overlays for disconnected displays
        let activeIDs = Set(discovered.map { $0.id })
        for (id, window) in dimmingOverlays where !activeIDs.contains(id) {
            window.orderOut(nil)
            dimmingOverlays.removeValue(forKey: id)
        }

        displays = discovered
        updateDimmingOverlayFrames()
    }

    func setBrightness(_ value: Double, for displayID: CGDirectDisplayID) {
        let clamped = max(0.05, min(1.0, value))
        guard let index = displays.firstIndex(where: { $0.id == displayID }) else { return }
        displays[index].brightness = clamped

        let device = displays[index]
        switch device.mode {
        case .nativeBuiltIn:
            writeBuiltInBrightness(clamped, for: displayID)
        case .hardwareDDC:
            setSoftwareDimming(brightness: 1.0, for: displayID)
            writeDDCBrightness(clamped, for: displayID)
        case .softwareDimming:
            setSoftwareDimming(brightness: clamped, for: displayID)
        }
    }

    func toggleExternalMode(for displayID: CGDirectDisplayID) {
        guard let index = displays.firstIndex(where: { $0.id == displayID }) else { return }
        guard !displays[index].isBuiltIn else { return }

        if displays[index].mode == .hardwareDDC {
            displays[index].mode = .softwareDimming
            setSoftwareDimming(brightness: displays[index].brightness, for: displayID)
        } else if displays[index].supportsDDC {
            displays[index].mode = .hardwareDDC
            setSoftwareDimming(brightness: 1.0, for: displayID)
            writeDDCBrightness(displays[index].brightness, for: displayID)
        }
    }

    // MARK: - Built-in Display Brightness

    func readCurrentBuiltInBrightness() -> Double? {
        guard let builtInID = displays.first(where: { $0.isBuiltIn })?.id ?? findBuiltInDisplayID() else {
            return nil
        }
        return readBuiltInBrightness(builtInID)
    }

    func syncBuiltInBrightnessValue(_ value: Double) {
        if let index = displays.firstIndex(where: { $0.isBuiltIn }) {
            displays[index].brightness = max(0, min(1, value))
        }
    }

    private func findBuiltInDisplayID() -> CGDirectDisplayID? {
        var count: UInt32 = 0
        CGGetOnlineDisplayList(0, nil, &count)
        guard count > 0 else { return nil }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetOnlineDisplayList(count, &ids, &count)
        return ids.first(where: { CGDisplayIsBuiltin($0) != 0 })
    }

    private func readBuiltInBrightness(_ displayID: CGDirectDisplayID) -> Double? {
        if let getFn = getCoreDisplayBrightness {
            let value = getFn(displayID)
            if value >= 0.0 && value <= 1.0 {
                return value
            }
        }
        if let getDS = getDisplayServicesBrightness {
            var value: Float = 0
            if getDS(displayID, &value) == 0 {
                return Double(value)
            }
        }
        return nil
    }

    private func writeBuiltInBrightness(_ brightness: Double, for displayID: CGDirectDisplayID) {
        if let setFn = setCoreDisplayBrightness {
            setFn(displayID, brightness)
            return
        }
        if let setDS = setDisplayServicesBrightness {
            _ = setDS(displayID, Float(brightness))
        }
    }

    // MARK: - Apple Silicon External DDC/CI

    #if arch(arm64)
    private func discoverExternalAVServices() -> [CFTypeRef] {
        guard let createFn = avServiceCreateWithService else { return [] }
        guard let matching = IOServiceMatching("DCPAVServiceProxy") else { return [] }

        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return []
        }
        defer { IOObjectRelease(iterator) }

        var services: [CFTypeRef] = []
        var entry = IOIteratorNext(iterator)
        while entry != 0 {
            defer {
                IOObjectRelease(entry)
                entry = IOIteratorNext(iterator)
            }

            if let location = IORegistryEntryCreateCFProperty(entry, "Location" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String,
               location == "Embedded" {
                continue
            }

            if let avService = createFn(kCFAllocatorDefault, entry)?.takeRetainedValue() {
                services.append(avService)
            }
        }
        return services
    }
    #endif

    private func writeDDCBrightness(_ brightness: Double, for displayID: CGDirectDisplayID) {
        #if arch(arm64)
        guard let avService = ddcServices[displayID],
              let writeFn = avServiceWriteI2C else {
            DispatchQueue.main.async {
                self.fallbackToSoftwareDimming(for: displayID, brightness: brightness)
            }
            return
        }

        let level = UInt16(max(0, min(100, Int(round(brightness * 100)))))
        let highByte = UInt8((level >> 8) & 0xFF)
        let lowByte = UInt8(level & 0xFF)

        // VCP 0x10 = Luminance
        let vcpCode: UInt8 = 0x10
        var packet: [UInt8] = [0x84, 0x03, vcpCode, highByte, lowByte, 0x00]
        var checksum: UInt8 = 0x6E ^ 0x51
        for i in 0..<5 {
            checksum ^= packet[i]
        }
        packet[5] = checksum

        ddcQueue.async { [weak self] in
            var result: IOReturn = kIOReturnError
            for attempt in 0..<2 {
                result = packet.withUnsafeMutableBytes { rawBuffer -> IOReturn in
                    guard let baseAddress = rawBuffer.baseAddress else { return kIOReturnBadArgument }
                    return writeFn(avService, 0x37, 0x51, baseAddress, UInt32(rawBuffer.count))
                }
                if result == kIOReturnSuccess {
                    break
                }
                if attempt == 0 {
                    usleep(12_000)
                }
            }

            if result != kIOReturnSuccess {
                DispatchQueue.main.async {
                    self?.fallbackToSoftwareDimming(for: displayID, brightness: brightness)
                }
            }
        }
        #else
        fallbackToSoftwareDimming(for: displayID, brightness: brightness)
        #endif
    }

    private func fallbackToSoftwareDimming(for displayID: CGDirectDisplayID, brightness: Double) {
        guard let index = displays.firstIndex(where: { $0.id == displayID }) else { return }
        displays[index].mode = .softwareDimming
        setSoftwareDimming(brightness: brightness, for: displayID)
    }

    // MARK: - Software Dimming Overlay Fallback

    private func setSoftwareDimming(brightness: Double, for displayID: CGDirectDisplayID) {
        let clamped = max(0.1, min(1.0, brightness))
        if clamped >= 0.99 {
            if let window = dimmingOverlays.removeValue(forKey: displayID) {
                window.orderOut(nil)
            }
            return
        }

        guard let screen = screen(for: displayID) else { return }
        let overlay: NSWindow
        if let existing = dimmingOverlays[displayID] {
            overlay = existing
            overlay.setFrame(screen.frame, display: true)
        } else {
            let window = NSWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.backgroundColor = .black
            window.isOpaque = false
            window.hasShadow = false
            window.ignoresMouseEvents = true
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
            dimmingOverlays[displayID] = window
            overlay = window
        }

        // Cap dimming opacity at 82% so external display never goes completely unreadable
        overlay.alphaValue = CGFloat((1.0 - clamped) * 0.82)
        overlay.orderFrontRegardless()
    }

    private func updateDimmingOverlayFrames() {
        for (displayID, window) in dimmingOverlays {
            if let screen = screen(for: displayID) {
                window.setFrame(screen.frame, display: true)
            }
        }
    }

    private func removeAllDimmingOverlays() {
        for (_, window) in dimmingOverlays {
            window.orderOut(nil)
        }
        dimmingOverlays.removeAll()
    }

    private func screen(for displayID: CGDirectDisplayID) -> NSScreen? {
        NSScreen.screens.first { screen in
            let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            return number?.uint32Value == displayID
        }
    }

    private func displayName(for displayID: CGDirectDisplayID, isBuiltIn: Bool) -> String {
        if let screen = screen(for: displayID) {
            return screen.localizedName
        }
        return isBuiltIn ? "Built-in Retina Display" : "External Display"
    }

    // MARK: - System Audio Output Volume (CoreAudio)

    func refreshSystemAudio() {
        refreshSystemAudioSync()
    }

    func refreshSystemAudioSync() {
        guard let deviceID = defaultOutputDeviceID() else { return }

        var volume: Float32 = 0.5
        var size = UInt32(MemoryLayout<Float32>.size)
        var volumeAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )

        if AudioObjectHasProperty(deviceID, &volumeAddress) {
            let status = AudioObjectGetPropertyData(deviceID, &volumeAddress, 0, nil, &size, &volume)
            if status == noErr {
                self.systemVolume = Double(max(0, min(1, volume)))
            }
        }

        var muted: UInt32 = 0
        var muteSize = UInt32(MemoryLayout<UInt32>.size)
        var muteAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(deviceID, &muteAddress) {
            let status = AudioObjectGetPropertyData(deviceID, &muteAddress, 0, nil, &muteSize, &muted)
            if status == noErr {
                self.isMuted = (muted != 0)
            }
        }
    }

    func setSystemVolume(_ value: Double) {
        let clamped = Float32(max(0.0, min(1.0, value)))
        systemVolume = Double(clamped)
        if clamped > 0.01 && isMuted {
            setMuted(false)
        }

        guard let deviceID = defaultOutputDeviceID() else { return }
        var volume = clamped
        let size = UInt32(MemoryLayout<Float32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )

        if AudioObjectHasProperty(deviceID, &address) {
            _ = AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &volume)
        }
    }

    func toggleMute() {
        setMuted(!isMuted)
    }

    func setMuted(_ mute: Bool) {
        isMuted = mute
        guard let deviceID = defaultOutputDeviceID() else { return }
        var muteValue: UInt32 = mute ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(deviceID, &address) {
            _ = AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &muteValue)
        }
    }

    private func defaultOutputDeviceID() -> AudioDeviceID? {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        return status == noErr ? deviceID : nil
    }
}
