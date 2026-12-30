import AudioToolbox
import Combine
import CoreAudio
import CoreGraphics
import Foundation
import SwiftUI

enum NotchHUDPayload: Equatable {
    case volume(level: Double, isMuted: Bool)
    case brightness(level: Double)
    case batteryPluggedIn(percent: Int, watts: Double)
    case batteryUnplugged(percent: Int)
    case batteryLow(percent: Int)
    case timerCompleted(title: String, subtitle: String, color: Color)

    var isSliderHUD: Bool {
        switch self {
        case .volume, .brightness: return true
        default: return false
        }
    }
}

final class NotchHUDService: ObservableObject {
    @Published private(set) var activeHUD: NotchHUDPayload?
    @Published var isHardwareHUDEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isHardwareHUDEnabled, forKey: "notchflow.hud.enabled")
        }
    }

    private weak var monitorService: MonitorControlService?
    private var cancellables = Set<AnyCancellable>()
    private var brightnessPollTimer: Timer?
    private var dismissWorkItem: DispatchWorkItem?

    private var lastObservedVolume: Double = -1
    private var lastObservedMuted: Bool = false
    private var lastObservedBrightness: Double = -1
    private var suppressHardwareUntil: Date = .distantPast

    private var listeningDeviceID: AudioDeviceID = 0
    private var volumeListenerBlock: AudioObjectPropertyListenerBlock?
    private var muteListenerBlock: AudioObjectPropertyListenerBlock?

    init(
        monitorService: MonitorControlService,
        statsService: SystemStatsService,
        timerService: TimerCountdownService
    ) {
        let saved = UserDefaults.standard.object(forKey: "notchflow.hud.enabled") as? Bool
        self.isHardwareHUDEnabled = saved ?? true
        self.monitorService = monitorService

        // Seed initial hardware baselines silently
        self.lastObservedVolume = monitorService.systemVolume
        self.lastObservedMuted = monitorService.isMuted
        if let initialB = monitorService.readCurrentBuiltInBrightness() {
            self.lastObservedBrightness = initialB
        }

        // Subscribe to battery plug-in / unplug / low-battery pop-out events
        statsService.batteryEventPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] event in
                switch event {
                case .pluggedIn(let pct, let watts):
                    self?.present(.batteryPluggedIn(percent: pct, watts: watts), duration: 3.2)
                case .unplugged(let pct):
                    self?.present(.batteryUnplugged(percent: pct), duration: 2.6)
                case .lowBattery(let pct):
                    self?.present(.batteryLow(percent: pct), duration: 4.0)
                }
            }
            .store(in: &cancellables)

        // Subscribe to completed timer / Pomodoro alerts
        timerService.$lastCompletedAlert
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] alert in
                self?.present(.timerCompleted(title: alert.title, subtitle: alert.subtitle, color: alert.color), duration: 4.8)
            }
            .store(in: &cancellables)

        registerCoreAudioListeners()
        startBrightnessWatcher()
    }

    deinit {
        brightnessPollTimer?.invalidate()
        dismissWorkItem?.cancel()
        unregisterCoreAudioListeners()
    }

    func suppressExternalHUD(for seconds: TimeInterval = 0.45) {
        suppressHardwareUntil = Date().addingTimeInterval(seconds)
    }

    func present(_ payload: NotchHUDPayload, duration: TimeInterval) {
        dismissWorkItem?.cancel()
        withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
            activeHUD = payload
        }
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                self?.activeHUD = nil
            }
        }
        dismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    func dismissNow() {
        dismissWorkItem?.cancel()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            activeHUD = nil
        }
    }

    // MARK: - CoreAudio Real-Time Volume Key Listener

    private func registerCoreAudioListeners() {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var defaultAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &defaultAddr,
            0,
            nil,
            &size,
            &deviceID
        ) == noErr, deviceID != 0 else { return }

        listeningDeviceID = deviceID

        var volAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        let volBlock: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.handleVolumeHardwareChange()
            }
        }
        volumeListenerBlock = volBlock
        if AudioObjectHasProperty(deviceID, &volAddr) {
            AudioObjectAddPropertyListenerBlock(deviceID, &volAddr, DispatchQueue.main, volBlock)
        }

        var muteAddr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        let muteBlock: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.handleVolumeHardwareChange()
            }
        }
        muteListenerBlock = muteBlock
        if AudioObjectHasProperty(deviceID, &muteAddr) {
            AudioObjectAddPropertyListenerBlock(deviceID, &muteAddr, DispatchQueue.main, muteBlock)
        }
    }

    private func unregisterCoreAudioListeners() {
        guard listeningDeviceID != 0 else { return }
        if let volBlock = volumeListenerBlock {
            var volAddr = AudioObjectPropertyAddress(
                mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            AudioObjectRemovePropertyListenerBlock(listeningDeviceID, &volAddr, DispatchQueue.main, volBlock)
        }
        if let muteBlock = muteListenerBlock {
            var muteAddr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: kAudioObjectPropertyElementMain
            )
            AudioObjectRemovePropertyListenerBlock(listeningDeviceID, &muteAddr, DispatchQueue.main, muteBlock)
        }
    }

    private func handleVolumeHardwareChange() {
        guard let monitor = monitorService else { return }
        monitor.refreshSystemAudioSync()

        let currentVol = monitor.systemVolume
        let currentMute = monitor.isMuted

        let changed = abs(currentVol - lastObservedVolume) > 0.004 || currentMute != lastObservedMuted
        lastObservedVolume = currentVol
        lastObservedMuted = currentMute

        guard isHardwareHUDEnabled, changed, Date() >= suppressHardwareUntil else { return }
        present(.volume(level: currentMute ? 0 : currentVol, isMuted: currentMute), duration: 1.6)
    }

    // MARK: - Lightweight Built-in Brightness Key Watcher

    private func startBrightnessWatcher() {
        brightnessPollTimer = Timer.scheduledTimer(withTimeInterval: 0.16, repeats: true) { [weak self] _ in
            self?.checkBrightnessChange()
        }
    }

    private func checkBrightnessChange() {
        guard let monitor = monitorService,
              let current = monitor.readCurrentBuiltInBrightness() else { return }

        if lastObservedBrightness < 0 {
            lastObservedBrightness = current
            return
        }

        if abs(current - lastObservedBrightness) > 0.008 {
            lastObservedBrightness = current
            monitor.syncBuiltInBrightnessValue(current)
            guard isHardwareHUDEnabled, Date() >= suppressHardwareUntil else { return }
            present(.brightness(level: current), duration: 1.6)
        }
    }
}
