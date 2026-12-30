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

    init() {
        ramTotalGB = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0
        sampleAll()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.sampleAll()
        }
    }

    deinit {
        timer?.invalidate()
    }

    func sampleAll() {
        sampleCPU()
        sampleRAM()
        sampleNetwork()
        sampleBattery()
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

    private func ioRegInt(_ service: io_service_t, key: String) -> Int? {
        guard let val = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() else {
            return nil
        }
        return (val as? NSNumber)?.intValue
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
