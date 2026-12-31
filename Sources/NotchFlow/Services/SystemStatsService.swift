import Combine
import Darwin
import Foundation
import IOKit
import IOKit.ps

struct BatterySnapshot: Equatable {
    var hasBattery: Bool = false
    var percentage: Int = 100
    var isPluggedIn: Bool = true
    var isCharging: Bool = false
    var healthPercent: Int = 100
    var cycleCount: Int = 0
    var watts: Double = 0
    var timeRemainingMinutes: Int? = nil
    var temperatureC: Double? = nil

    var formattedTimeRemaining: String {
        guard let mins = timeRemainingMinutes, mins > 0, mins < 2000 else {
            return isCharging ? "Calculating…" : (isPluggedIn ? "Charged" : "—")
        }
        let h = mins / 60
        let m = mins % 60
        if h > 0 { return "\(h)h \(m)m" }
        return "\(m)m"
    }
}

enum ExternalDeviceKind: String, Equatable {
    case airpods
    case airpodsMax
    case headphones
    case mouse
    case keyboard
    case trackpad
    case gamepad
    case accessory

    var sfSymbol: String {
        switch self {
        case .airpods: return "airpodspro"
        case .airpodsMax: return "airpodsmax"
        case .headphones: return "headphones"
        case .mouse: return "magicmouse.fill"
        case .keyboard: return "keyboard.fill"
        case .trackpad: return "trackpad.fill"
        case .gamepad: return "gamecontroller.fill"
        case .accessory: return "bolt.batteryblock.fill"
        }
    }

    var sortPriority: Int {
        switch self {
        case .airpods, .airpodsMax, .headphones: return 0
        case .mouse: return 1
        case .keyboard: return 2
        case .trackpad: return 3
        case .gamepad: return 4
        case .accessory: return 5
        }
    }
}

struct ExternalDeviceBattery: Identifiable, Equatable {
    let id: String
    let name: String
    let kind: ExternalDeviceKind
    let primaryPercent: Int
    let leftPercent: Int?
    let rightPercent: Int?
    let casePercent: Int?
    let isCharging: Bool

    var hasEarbudBreakdown: Bool {
        leftPercent != nil || rightPercent != nil
    }
}

enum BatteryPopEvent: Equatable {
    case pluggedIn(percent: Int, watts: Double)
    case unplugged(percent: Int)
    case lowBattery(percent: Int)
}

final class SystemStatsService: ObservableObject {
    @Published private(set) var cpuUsage: Double = 0 // 0...1
    @Published private(set) var cpuHistory: [Double] = Array(repeating: 0, count: 24)
    @Published private(set) var ramUsedGB: Double = 0
    @Published private(set) var ramTotalGB: Double = 16
    @Published private(set) var ramUsage: Double = 0 // 0...1
    @Published private(set) var downloadBytesPerSec: Double = 0
    @Published private(set) var uploadBytesPerSec: Double = 0
    @Published private(set) var netDownHistory: [Double] = Array(repeating: 0, count: 24)
    @Published private(set) var battery: BatterySnapshot = BatterySnapshot()
    @Published private(set) var connectedDevices: [ExternalDeviceBattery] = []
    @Published private(set) var isScanningDevices: Bool = false

    let batteryEventPublisher = PassthroughSubject<BatteryPopEvent, Never>()

    private var timer: Timer?
    private var prevCPUUser: UInt32 = 0
    private var prevCPUSystem: UInt32 = 0
    private var prevCPUIdle: UInt32 = 0
    private var prevCPUNice: UInt32 = 0
    private var hasPrevCPU = false

    private var prevInBytes: UInt64 = 0
    private var prevOutBytes: UInt64 = 0
    private var prevNetSampleTime: Date?

    private var hasBaselineBattery = false
    private var lastPluggedIn: Bool = true
    private var lastLowBatteryThresholdNotified: Int = 100

    private let bluetoothQueue = DispatchQueue(label: "com.notchflow.btbattery", qos: .utility)
    private var lastExternalScanTime: Date = .distantPast
    private var isBluetoothScanInFlight = false

    init() {
        ramTotalGB = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0
        sampleAll(forceDeviceScan: true)
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.sampleAll(forceDeviceScan: false)
        }
    }

    deinit {
        timer?.invalidate()
    }

    func sampleAll(forceDeviceScan: Bool = false) {
        sampleCPU()
        sampleRAM()
        sampleNetwork()
        sampleBattery()
        refreshExternalDevices(force: forceDeviceScan)
    }

    // MARK: - CPU Usage (Mach host_statistics)

    private func sampleCPU() {
        var count = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        var info = host_cpu_load_info_data_t()
        let result = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else { return }

        let user = info.cpu_ticks.0
        let system = info.cpu_ticks.1
        let idle = info.cpu_ticks.2
        let nice = info.cpu_ticks.3

        if hasPrevCPU {
            let dUser = Double(user &- prevCPUUser)
            let dSys = Double(system &- prevCPUSystem)
            let dIdle = Double(idle &- prevCPUIdle)
            let dNice = Double(nice &- prevCPUNice)
            let total = dUser + dSys + dIdle + dNice
            if total > 0 {
                let usage = max(0, min(1, (dUser + dSys + dNice) / total))
                cpuUsage = usage
                cpuHistory.append(usage)
                if cpuHistory.count > 24 { cpuHistory.removeFirst() }
            }
        }

        prevCPUUser = user
        prevCPUSystem = system
        prevCPUIdle = idle
        prevCPUNice = nice
        hasPrevCPU = true
    }

    // MARK: - RAM Usage (Mach host_statistics64)

    private func sampleRAM() {
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        var vmStat = vm_statistics64_data_t()
        let result = withUnsafeMutablePointer(to: &vmStat) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else { return }

        let pageSize = UInt64(max(4096, getpagesize()))
        let active = UInt64(vmStat.active_count)
        let wired = UInt64(vmStat.wire_count)
        let compressed = UInt64(vmStat.compressor_page_count)
        let usedBytes = (active + wired + compressed) * pageSize
        let totalBytes = ProcessInfo.processInfo.physicalMemory

        ramUsedGB = Double(usedBytes) / 1_073_741_824.0
        ramTotalGB = Double(totalBytes) / 1_073_741_824.0
        ramUsage = totalBytes > 0 ? max(0, min(1, Double(usedBytes) / Double(totalBytes))) : 0
    }

    // MARK: - Network Up / Down Speed (getifaddrs)

    private func sampleNetwork() {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return }
        defer { freeifaddrs(firstAddr) }

        var totalIn: UInt64 = 0
        var totalOut: UInt64 = 0

        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = cursor {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0

            if isUp && !isLoopback,
               let addr = current.pointee.ifa_addr,
               addr.pointee.sa_family == UInt8(AF_LINK),
               let dataPtr = current.pointee.ifa_data {
                let ifData = dataPtr.assumingMemoryBound(to: if_data.self).pointee
                totalIn &+= UInt64(ifData.ifi_ibytes)
                totalOut &+= UInt64(ifData.ifi_obytes)
            }
            cursor = current.pointee.ifa_next
        }

        let now = Date()
        if let prevTime = prevNetSampleTime {
            let dt = now.timeIntervalSince(prevTime)
            if dt > 0.2 {
                let dIn = totalIn >= prevInBytes ? Double(totalIn - prevInBytes) : 0
                let dOut = totalOut >= prevOutBytes ? Double(totalOut - prevOutBytes) : 0
                downloadBytesPerSec = dIn / dt
                uploadBytesPerSec = dOut / dt
                netDownHistory.append(downloadBytesPerSec)
                if netDownHistory.count > 24 { netDownHistory.removeFirst() }
            }
        }

        prevInBytes = totalIn
        prevOutBytes = totalOut
        prevNetSampleTime = now
    }

    // MARK: - Battery Health, Wattage & Pop-Out Event Detection

    private func sampleBattery() {
        var snap = BatterySnapshot()

        if let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
           let sources = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef],
           let first = sources.first,
           let desc = IOPSGetPowerSourceDescription(blob, first)?.takeUnretainedValue() as? [String: Any] {
            snap.hasBattery = true
            let currentCap = desc[kIOPSCurrentCapacityKey] as? Int ?? 100
            let maxCap = max(1, desc[kIOPSMaxCapacityKey] as? Int ?? 100)
            snap.percentage = max(0, min(100, Int(round(Double(currentCap) / Double(maxCap) * 100.0))))

            let state = desc[kIOPSPowerSourceStateKey] as? String ?? ""
            snap.isPluggedIn = (state == kIOPSACPowerValue)
            snap.isCharging = (desc[kIOPSIsChargingKey] as? Bool) ?? false

            if snap.isCharging {
                let toFull = desc[kIOPSTimeToFullChargeKey] as? Int
                snap.timeRemainingMinutes = (toFull ?? -1) > 0 ? toFull : nil
            } else if !snap.isPluggedIn {
                let toEmpty = desc[kIOPSTimeToEmptyKey] as? Int
                snap.timeRemainingMinutes = (toEmpty ?? -1) > 0 ? toEmpty : nil
            }
        }

        // Read rich hardware metrics from AppleSmartBattery IORegistry
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        if service != 0 {
            defer { IOObjectRelease(service) }
            snap.hasBattery = true

            if let cycles = ioRegInt(service, key: "CycleCount") {
                snap.cycleCount = cycles
            }

            let designCap = ioRegInt(service, key: "DesignCapacity") ?? 0
            let rawMaxCap = ioRegInt(service, key: "AppleRawMaxCapacity")
                ?? ioRegInt(service, key: "NominalChargeCapacity")
                ?? 0
            if designCap > 0 && rawMaxCap > 0 {
                snap.healthPercent = max(1, min(100, Int(round(Double(rawMaxCap) / Double(designCap) * 100.0))))
            }

            if let adapter = IORegistryEntryCreateCFProperty(service, "AdapterDetails" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any],
               let watts = adapter["Watts"] as? Int, watts > 0 {
                snap.watts = Double(watts)
            } else if let mV = ioRegInt(service, key: "Voltage"),
                      let mA = ioRegInt(service, key: "InstantAmperage") {
                let computed = abs(Double(mV) * Double(mA)) / 1_000_000.0
                if computed > 0.5 && computed < 250 {
                    snap.watts = computed
                }
            }

            if let rawTemp = ioRegInt(service, key: "Temperature"), rawTemp > 0 {
                snap.temperatureC = Double(rawTemp) / 100.0
            }
        }

        // Detect plug-in / unplug / low-battery events for smooth Dynamic Island pop-outs
        if snap.hasBattery {
            if hasBaselineBattery {
                if snap.isPluggedIn != lastPluggedIn {
                    if snap.isPluggedIn {
                        lastLowBatteryThresholdNotified = 100
                        batteryEventPublisher.send(.pluggedIn(percent: snap.percentage, watts: snap.watts))
                    } else {
                        batteryEventPublisher.send(.unplugged(percent: snap.percentage))
                    }
                } else if !snap.isPluggedIn {
                    if snap.percentage <= 10 && lastLowBatteryThresholdNotified > 10 {
                        lastLowBatteryThresholdNotified = 10
                        batteryEventPublisher.send(.lowBattery(percent: snap.percentage))
                    } else if snap.percentage <= 20 && lastLowBatteryThresholdNotified > 20 {
                        lastLowBatteryThresholdNotified = 20
                        batteryEventPublisher.send(.lowBattery(percent: snap.percentage))
                    }
                }
            }
            lastPluggedIn = snap.isPluggedIn
            hasBaselineBattery = true
        }

        battery = snap
    }

    // MARK: - Connected Bluetooth & HID Device Batteries (AirPods, Mouse, Keyboard, Trackpad, Headphones)

    func refreshExternalDevices(force: Bool = false) {
        let now = Date()
        if !force {
            guard now.timeIntervalSince(lastExternalScanTime) >= 12.0 else { return }
        }
        guard !isBluetoothScanInFlight else { return }

        isBluetoothScanInFlight = true
        lastExternalScanTime = now
        if force {
            DispatchQueue.main.async { [weak self] in
                self?.isScanningDevices = true
            }
        }

        bluetoothQueue.async { [weak self] in
            guard let self else { return }
            let hidDevices = self.readIOKitHIDBatteries()
            let btDevices = self.readSystemProfilerBluetoothBatteries()
            let merged = self.mergeExternalDevices(btDevices: btDevices, hidDevices: hidDevices)

            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.connectedDevices = merged
                self.isScanningDevices = false
                self.isBluetoothScanInFlight = false
            }
        }
    }

    /// Reads connected Apple & third-party Bluetooth/wireless HID peripherals directly from IORegistry.
    private func readIOKitHIDBatteries() -> [ExternalDeviceBattery] {
        var found: [ExternalDeviceBattery] = []
        let serviceClasses = ["AppleDeviceManagementHIDEventService", "IOBluetoothHIDDriver"]

        for className in serviceClasses {
            guard let matching = IOServiceMatching(className) else { continue }
            var iterator: io_iterator_t = 0
            guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
                continue
            }
            defer { IOObjectRelease(iterator) }

            var entry = IOIteratorNext(iterator)
            while entry != 0 {
                defer {
                    IOObjectRelease(entry)
                    entry = IOIteratorNext(iterator)
                }

                guard let pct = ioRegInt(entry, key: "BatteryPercent"), pct >= 0, pct <= 100 else {
                    continue
                }
                let rawName = (ioRegString(entry, key: "Product") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !rawName.isEmpty else { continue }

                // Skip built-in MacBook internal keyboard/trackpad entries if they ever expose a battery field
                let lower = rawName.lowercased()
                if lower.contains("internal") || lower.contains("apple internal") {
                    continue
                }

                let address = Self.normalizeDeviceKey(
                    ioRegString(entry, key: "DeviceAddress")
                        ?? ioRegString(entry, key: "SerialNumber")
                        ?? rawName
                )
                let kind = Self.classifyDeviceKind(name: rawName, minorType: nil)
                let isCharging = (ioRegInt(entry, key: "BatteryStatusFlags") ?? 0) == 1

                found.append(
                    ExternalDeviceBattery(
                        id: address,
                        name: rawName,
                        kind: kind,
                        primaryPercent: pct,
                        leftPercent: nil,
                        rightPercent: nil,
                        casePercent: nil,
                        isCharging: isCharging
                    )
                )
            }
        }
        return found
    }

    /// Reads connected Bluetooth devices (especially AirPods L/R/Case, AirPods Max, Beats, Bose/Sony, Logitech mice)
    /// from macOS `system_profiler SPBluetoothDataType -json` on a background utility queue.
    private func readSystemProfilerBluetoothBatteries() -> [ExternalDeviceBattery] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["SPBluetoothDataType", "-json"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return []
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0, !data.isEmpty else { return [] }

        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let btList = root["SPBluetoothDataType"] as? [[String: Any]] else {
            return []
        }

        var devices: [ExternalDeviceBattery] = []
        for section in btList {
            guard let connectedArray = section["device_connected"] as? [[String: Any]] else {
                continue
            }
            for entry in connectedArray {
                for (deviceName, rawValue) in entry {
                    guard let info = rawValue as? [String: Any] else { continue }
                    let mainPct = Self.parsePercent(info["device_batteryLevelMain"])
                    let leftPct = Self.parsePercent(info["device_batteryLevelLeft"])
                    let rightPct = Self.parsePercent(info["device_batteryLevelRight"])
                    let casePct = Self.parsePercent(info["device_batteryLevelCase"])

                    let availableBuds = [leftPct, rightPct].compactMap { $0 }
                    guard let primary = mainPct ?? availableBuds.min() ?? casePct else {
                        continue
                    }

                    let minorType = info["device_minorType"] as? String
                    let kind = Self.classifyDeviceKind(name: deviceName, minorType: minorType)
                    let rawAddr = (info["device_address"] as? String) ?? deviceName
                    let id = Self.normalizeDeviceKey(rawAddr)

                    devices.append(
                        ExternalDeviceBattery(
                            id: id,
                            name: deviceName,
                            kind: kind,
                            primaryPercent: primary,
                            leftPercent: leftPct,
                            rightPercent: rightPct,
                            casePercent: casePct,
                            isCharging: false
                        )
                    )
                }
            }
        }
        return devices
    }

    private func mergeExternalDevices(
        btDevices: [ExternalDeviceBattery],
        hidDevices: [ExternalDeviceBattery]
    ) -> [ExternalDeviceBattery] {
        var byID: [String: ExternalDeviceBattery] = [:]
        var seenNames: Set<String> = []

        // Prefer Bluetooth entries first (they include rich AirPods Left / Right / Case breakdown)
        for dev in btDevices {
            byID[dev.id] = dev
            seenNames.insert(dev.name.lowercased())
        }

        for dev in hidDevices {
            if let existing = byID[dev.id] {
                // Keep richer Bluetooth breakdown, but preserve charging flag if IOKit detected it
                if dev.isCharging && !existing.isCharging {
                    byID[dev.id] = ExternalDeviceBattery(
                        id: existing.id,
                        name: existing.name,
                        kind: existing.kind,
                        primaryPercent: existing.primaryPercent,
                        leftPercent: existing.leftPercent,
                        rightPercent: existing.rightPercent,
                        casePercent: existing.casePercent,
                        isCharging: true
                    )
                }
            } else if !seenNames.contains(dev.name.lowercased()) {
                byID[dev.id] = dev
                seenNames.insert(dev.name.lowercased())
            }
        }

        return byID.values.sorted { lhs, rhs in
            if lhs.kind.sortPriority != rhs.kind.sortPriority {
                return lhs.kind.sortPriority < rhs.kind.sortPriority
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    private static func parsePercent(_ raw: Any?) -> Int? {
        if let num = raw as? NSNumber {
            let v = num.intValue
            return (v >= 0 && v <= 100) ? v : nil
        }
        if let str = raw as? String {
            let digits = str.trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "%", with: "")
            if let v = Int(digits), v >= 0, v <= 100 {
                return v
            }
        }
        return nil
    }

    private static func normalizeDeviceKey(_ raw: String) -> String {
        raw.lowercased()
            .replacingOccurrences(of: ":", with: "")
            .replacingOccurrences(of: "-", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func classifyDeviceKind(name: String, minorType: String?) -> ExternalDeviceKind {
        let lower = name.lowercased()
        let minor = (minorType ?? "").lowercased()

        if lower.contains("airpods max") {
            return .airpodsMax
        }
        if lower.contains("airpod") || lower.contains("earbud") || lower.contains("beats fit") || lower.contains("powerbeats") {
            return .airpods
        }
        if lower.contains("mouse") || lower.contains("mx master") || lower.contains("mx anywhere")
            || lower.contains("mx vertical") || lower.contains("lift") || lower.contains("g pro")
            || lower.contains("viper") || lower.contains("deathadder") || minor.contains("mouse") {
            return .mouse
        }
        if lower.contains("trackpad") || minor.contains("trackpad") {
            return .trackpad
        }
        if lower.contains("keyboard") || lower.contains("keychron") || lower.contains("hhkb")
            || lower.contains("nuphy") || minor.contains("keyboard") {
            return .keyboard
        }
        if lower.contains("headphone") || lower.contains("beats") || lower.contains("wh-1000")
            || lower.contains("qc") || lower.contains("bose") || lower.contains("sony")
            || lower.contains("sennheiser") || minor.contains("headphone") || minor.contains("headset") || minor.contains("audio") {
            return .headphones
        }
        if lower.contains("controller") || lower.contains("dualsense") || lower.contains("dualshock")
            || lower.contains("xbox") || lower.contains("pro controller") || minor.contains("gamepad") {
            return .gamepad
        }
        return .accessory
    }

    private func ioRegInt(_ service: io_service_t, key: String) -> Int? {
        guard let val = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() else {
            return nil
        }
        return (val as? NSNumber)?.intValue
    }

    private func ioRegString(_ service: io_service_t, key: String) -> String? {
        guard let val = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() else {
            return nil
        }
        return val as? String
    }

    static func formatSpeed(_ bytesPerSec: Double) -> String {
        if bytesPerSec >= 1_048_576 {
            return String(format: "%.1f MB/s", bytesPerSec / 1_048_576.0)
        } else if bytesPerSec >= 1024 {
            return String(format: "%.0f KB/s", bytesPerSec / 1024.0)
        } else {
            return String(format: "%.0f B/s", max(0, bytesPerSec))
        }
    }
}
