import SwiftUI

struct CompactNotchView: View {
    @ObservedObject var state: NotchState
    @ObservedObject var music: AppleMusicService
    @ObservedObject var universalMedia: UniversalMediaService
    @ObservedObject var lyrics: LyricsService
    @ObservedObject var shelf: FileShelfService
    @ObservedObject var utilities: DisplayUtilitiesService
    @ObservedObject var timerService: TimerCountdownService
    @ObservedObject var todoService: TodoService
    @ObservedObject var hudService: NotchHUDService
    @ObservedObject var marketService: MarketWatchService

    var body: some View {
        VStack(spacing: 0) {
            // Top bar split cleanly around the physical MacBook Pro camera notch
            HStack(spacing: 0) {
                leftWing
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 10)

                // Center physical camera notch clearance
                Color.clear
                    .frame(width: max(state.notchWidth - 16, 150), height: state.notchHeight)

                rightWing
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 10)
            }
            .frame(height: state.notchHeight)

            // Below-notch Live Activity / HUD / External Audio / Lyrics / Timer / Event / Market Ticker strip
            if let hud = hudService.activeHUD {
                hudOverlayStrip(hud)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.94, anchor: .top)), removal: .opacity))
            } else if state.shouldShowExternalAudioBar {
                externalAudioStrip(universalMedia.externalMedia)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            } else if state.shouldShowCompactLyricBar {
                liveLyricsStrip
                    .transition(.opacity.combined(with: .move(edge: .top)))
            } else if let runningTimer = timerService.displayedNotchTimer {
                compactTimerStrip(runningTimer)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            } else if let pinnedEvent = timerService.pinnedNotchEvent {
                compactEventStrip(pinnedEvent)
                    .transition(.opacity)
            } else if let pinnedMarket = marketService.pinnedNotchItem {
                compactMarketStrip(pinnedMarket)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 10)
        .contentShape(Rectangle())
        .animation(NotchSpring.snappy, value: hudService.activeHUD)
        .animation(NotchSpring.snappy, value: state.shouldShowExternalAudioBar)
        .animation(NotchSpring.snappy, value: todoService.pendingCount)
        .onTapGesture {
            if hudService.activeHUD != nil {
                hudService.dismissNow()
            } else if state.isAnyAudioPlaying {
                state.expand(tab: .music)
            } else if timerService.displayedNotchTimer != nil {
                state.focusSubMode = .timers
                state.expand(tab: .focus)
            } else if timerService.pinnedNotchEvent != nil {
                state.focusSubMode = .events
                state.expand(tab: .focus)
            } else if marketService.pinnedNotchItem != nil {
                state.marketsSubMode = .watchlist
                state.expand(tab: .currency)
            } else {
                state.expand()
            }
        }
    }

    // MARK: - Left & Right Notch Wings

    @ViewBuilder
    private var leftWing: some View {
        if let hud = hudService.activeHUD {
            hudLeftIcon(hud)
        } else if state.shouldShowExternalAudioBar {
            let ext = universalMedia.externalMedia
            if let art = ext.artwork {
                Image(nsImage: art)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 21, height: 21)
                    .clipShape(RoundedRectangle(cornerRadius: 5.5, style: .continuous))
                    .shadow(color: ext.source.accentColor.opacity(ext.isPlaying ? 0.55 : 0.12), radius: 5)
                    .scaleEffect(ext.isPlaying ? 1.0 : 0.92)
                    .animation(NotchSpring.snappy, value: ext.isPlaying)
            } else {
                PlayingSymbolOrb(
                    icon: ext.source.badgeIcon,
                    color: ext.source.accentColor,
                    isPlaying: ext.isPlaying,
                    size: 21
                )
            }
        } else if music.track.hasTrack {
            if let art = music.track.artwork {
                Image(nsImage: art)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 21, height: 21)
                    .clipShape(RoundedRectangle(cornerRadius: 5.5, style: .continuous))
                    .shadow(color: music.artworkAccentColor.opacity(music.track.isPlaying ? 0.55 : 0.1), radius: 5)
                    .scaleEffect(music.track.isPlaying ? 1.0 : 0.92)
                    .animation(.spring(response: 0.3, dampingFraction: 0.75), value: music.track.isPlaying)
            } else {
                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                    .fill(music.artworkAccentColor.opacity(0.35))
                    .frame(width: 21, height: 21)
                    .overlay(
                        Image(systemName: "music.note")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(music.artworkAccentColor)
                    )
            }
        } else if let timer = timerService.displayedNotchTimer {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.18), lineWidth: 2.2)
                Circle()
                    .trim(from: 0, to: max(0.03, 1.0 - timer.progress))
                    .stroke(timer.color.color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: timer.color.color.opacity(0.7), radius: 3)
            }
            .frame(width: 17, height: 17)
        } else if let event = timerService.pinnedNotchEvent {
            Text(event.emoji)
                .font(.system(size: 13))
        } else if let market = marketService.pinnedNotchItem {
            Text(market.symbol)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.90))
                .lineLimit(1)
        } else if todoService.pendingCount > 0 {
            Image(systemName: "checklist")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Color(red: 0.56, green: 0.88, blue: 1.0))
        } else if utilities.isKeepAwakeEnabled {
            Image(systemName: "cup.and.saucer.fill")
                .font(.system(size: 11))
                .foregroundColor(.orange)
        } else {
            ZStack {
                Circle()
                    .strokeBorder(Color(red: 0.60, green: 0.88, blue: 1.0).opacity(0.32), lineWidth: 0.8)
                    .frame(width: 10, height: 10)
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.85), Color(red: 0.56, green: 0.88, blue: 1.0).opacity(0.65)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 4.5, height: 4.5)
            }
        }
    }

    @ViewBuilder
    private var rightWing: some View {
        if let hud = hudService.activeHUD {
            hudRightLabel(hud)
        } else if state.shouldShowExternalAudioBar {
            let ext = universalMedia.externalMedia
            HStack(spacing: 6) {
                AudioVisualizerView(
                    isPlaying: ext.isPlaying,
                    barColor: ext.source.accentColor
                )
                if let timer = timerService.displayedNotchTimer {
                    Text(timer.formattedRemaining)
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(timer.color.color)
                }
            }
        } else if music.track.hasTrack {
            HStack(spacing: 6) {
                AudioVisualizerView(
                    isPlaying: music.track.isPlaying,
                    barColor: music.artworkAccentColor
                )
                if let timer = timerService.displayedNotchTimer {
                    Text(timer.formattedRemaining)
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(timer.color.color)
                } else if state.isHoverPeeking && todoService.pendingCount > 0 {
                    compactTodoBadge
                }
            }
        } else if let timer = timerService.displayedNotchTimer {
            Text(timer.formattedRemaining)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(timer.color.color)
                .contentTransition(.numericText())
        } else if let event = timerService.pinnedNotchEvent {
            Text(event.shortBadge)
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .foregroundColor(event.color.color)
        } else if let market = marketService.pinnedNotchItem {
            Text(market.formattedChange)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(market.trendColor)
                .lineLimit(1)
        } else if todoService.pendingCount > 0 {
            compactTodoBadge
        } else if !shelf.items.isEmpty {
            HStack(spacing: 3) {
                Image(systemName: "tray.full.fill")
                    .font(.system(size: 10))
                    .foregroundColor(.cyan)
                Text("\(shelf.items.count)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.85))
            }
        } else {
            Image(systemName: "chevron.down")
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(.white.opacity(0.28))
        }
    }

    private var compactTodoBadge: some View {
        Button(action: { state.expand(tab: .todo) }) {
            HStack(spacing: 3) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(Color(red: 0.56, green: 0.90, blue: 1.0))
                Text("\(todoService.pendingCount)")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.92))
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color(red: 0.46, green: 0.88, blue: 1.0).opacity(state.isHoverPeeking ? 0.24 : 0.14))
            .overlay(
                Capsule()
                    .strokeBorder(Color(red: 0.66, green: 0.92, blue: 1.0).opacity(state.isHoverPeeking ? 0.52 : 0.26), lineWidth: 0.7)
            )
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("\(todoService.pendingCount) pending task(s) — click to open To-Do")
    }

    // MARK: - Transient Volume / Brightness / Battery / Timer HUD Pop-Out

    @ViewBuilder
    private func hudLeftIcon(_ hud: NotchHUDPayload) -> some View {
        switch hud {
        case .volume(let level, let muted):
            Image(systemName: muted || level <= 0.01 ? "speaker.slash.fill" : (level < 0.35 ? "speaker.wave.1.fill" : (level < 0.7 ? "speaker.wave.2.fill" : "speaker.wave.3.fill")))
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(muted ? .white.opacity(0.45) : .white.opacity(0.92))
                .contentTransition(.symbolEffect(.replace))
        case .brightness:
            Image(systemName: "sun.max.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.92))
        case .batteryPluggedIn:
            Image(systemName: "bolt.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Color(red: 0.30, green: 0.84, blue: 0.50))
                .symbolEffect(.pulse)
        case .batteryUnplugged:
            Image(systemName: "battery.75")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.85))
        case .batteryLow:
            Image(systemName: "battery.25")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Color(red: 0.96, green: 0.34, blue: 0.34))
                .symbolEffect(.pulse)
        case .timerCompleted(_, _, let color):
            Image(systemName: "bell.and.waves.left.and.right.fill")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(color)
                .symbolEffect(.pulse)
        }
    }

    @ViewBuilder
    private func hudRightLabel(_ hud: NotchHUDPayload) -> some View {
        switch hud {
        case .volume(let level, let muted):
            Text(muted ? "Muted" : "\(Int(round(level * 100)))%")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(muted ? .white.opacity(0.45) : .white.opacity(0.92))
                .monospacedDigit()
                .contentTransition(.numericText())
        case .brightness(let level):
            Text("\(Int(round(level * 100)))%")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.92))
                .monospacedDigit()
                .contentTransition(.numericText())
        case .batteryPluggedIn(let pct, _):
            Text("\(pct)%")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(Color(red: 0.30, green: 0.84, blue: 0.50))
        case .batteryUnplugged(let pct):
            Text("\(pct)%")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.85))
        case .batteryLow(let pct):
            Text("\(pct)%")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(Color(red: 0.96, green: 0.34, blue: 0.34))
        case .timerCompleted(_, _, let color):
            Text("Done")
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .foregroundColor(color)
        }
    }

    @ViewBuilder
    private func hudOverlayStrip(_ hud: NotchHUDPayload) -> some View {
        switch hud {
        case .volume(let level, let muted):
            hudLiquidSlider(
                label: muted ? "Sound Muted" : "Volume",
                progress: muted ? 0 : level,
                gradient: muted
                    ? [Color.white.opacity(0.32), Color.white.opacity(0.22)]
                    : [Color.white.opacity(0.82), Color.white]
            )
        case .brightness(let level):
            hudLiquidSlider(
                label: "Brightness",
                progress: level,
                gradient: [Color.white.opacity(0.82), Color.white]
            )
        case .batteryPluggedIn(let pct, let watts):
            VStack(spacing: 4) {
                HStack(spacing: 6) {
                    Text("Charging")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(Color(red: 0.30, green: 0.84, blue: 0.50))
                    if watts > 1 {
                        Text(String(format: "· %.0fW Power", watts))
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.68))
                    }
                    Spacer()
                }
                hudLiquidBar(
                    progress: Double(pct) / 100.0,
                    gradient: [Color(red: 0.24, green: 0.76, blue: 0.44), Color(red: 0.32, green: 0.86, blue: 0.54)]
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 5)
        case .batteryUnplugged(let pct):
            VStack(spacing: 4) {
                HStack {
                    Text("On Battery Power")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.82))
                    Spacer()
                }
                hudLiquidBar(progress: Double(pct) / 100.0, gradient: [.white.opacity(0.70), .white.opacity(0.92)])
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 5)
        case .batteryLow(let pct):
            VStack(spacing: 4) {
                HStack {
                    Text("Low Battery — Plug in soon")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Color(red: 0.96, green: 0.34, blue: 0.34))
                    Spacer()
                }
                hudLiquidBar(progress: Double(pct) / 100.0, gradient: [Color(red: 0.96, green: 0.34, blue: 0.34), .orange])
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 5)
        case .timerCompleted(let title, let subtitle, let color):
            VStack(spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(color)
                Text(subtitle)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.8))
                    .lineLimit(1)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 5)
        }
    }

    private func hudLiquidSlider(label: String, progress: Double, gradient: [Color]) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(.white.opacity(0.62))
                .frame(minWidth: 54, alignment: .leading)

            hudLiquidBar(progress: progress, gradient: gradient)
        }
        .padding(.horizontal, 18)
        .padding(.top, 4)
        .padding(.bottom, 8)
    }

    private func hudLiquidBar(progress: Double, gradient: [Color]) -> some View {
        GeometryReader { geo in
            let clamped = max(0, min(1, progress))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.16))
                Capsule()
                    .fill(LinearGradient(colors: gradient, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(clamped > 0 ? 6 : 0, geo.size.width * CGFloat(clamped)))
                    .animation(NotchSpring.snappy, value: clamped)
            }
        }
        .frame(height: 5.5)
    }

    // MARK: - Non-Apple-Music Playing Strip (Spotify / YouTube / Browser / System Audio)

    private func externalAudioStrip(_ ext: ExternalMediaInfo) -> some View {
        let displayLine: String = {
            if !ext.subtitle.isEmpty && ext.subtitle != ext.title && !ext.title.contains(ext.subtitle) {
                return "\(ext.title) — \(ext.subtitle)"
            }
            return ext.title.isEmpty ? ext.source.displayName : ext.title
        }()

        return HStack(spacing: 7) {
            HStack(spacing: 3.5) {
                Image(systemName: ext.source.badgeIcon)
                    .font(.system(size: 8.5, weight: .bold))
                Text(ext.isPlaying ? "PLAYING" : "PAUSED")
                    .font(.system(size: 8.5, weight: .heavy, design: .rounded))
            }
            .foregroundColor(ext.isPlaying ? ext.source.accentColor : .white.opacity(0.55))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(ext.source.accentColor.opacity(ext.isPlaying ? 0.18 : 0.08))
            .clipShape(Capsule())

            MarqueeText(
                text: displayLine,
                font: .system(size: 11.5, weight: .semibold, design: .rounded),
                color: ext.isPlaying ? .white.opacity(0.94) : .white.opacity(0.55)
            )
            .frame(height: 16)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 6)
        .frame(height: 24)
    }

    // MARK: - Always-On Live Lyrics Strip

    private var liveLyricsStrip: some View {
        VStack(spacing: 2) {
            liveLyricPrimaryRow

            if state.liveLyricsStyle == .twoLineKaraoke {
                liveLyricSecondaryRow
            }

            compactProgressBar
                .padding(.horizontal, 18)
                .padding(.top, 2)
                .padding(.bottom, 4)
        }
        .padding(.horizontal, 10)
    }

    @ViewBuilder
    private var liveLyricPrimaryRow: some View {
        let primaryText = activeDisplayLine
        let transitionID = lyrics.currentLine?.id.uuidString ?? "\(music.track.persistentID)_\(primaryText)"

        HStack(spacing: 6) {
            Image(systemName: music.track.isPlaying ? "music.mic" : "pause.circle.fill")
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(music.track.isPlaying ? music.artworkAccentColor : .white.opacity(0.45))

            MarqueeText(
                text: primaryText,
                font: .system(size: 12, weight: .semibold, design: .rounded),
                color: music.track.isPlaying ? .white.opacity(0.96) : .white.opacity(0.58)
            )
            .frame(height: 17)
            .id(transitionID)
            .transition(
                .asymmetric(
                    insertion: .move(edge: .bottom).combined(with: .opacity),
                    removal: .move(edge: .top).combined(with: .opacity)
                )
            )
        }
        .padding(.horizontal, 8)
        .frame(height: 20)
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: transitionID)
    }

    @ViewBuilder
    private var liveLyricSecondaryRow: some View {
        let upcoming = secondaryDisplayLine
        Text(upcoming)
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundColor(.white.opacity(0.40))
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, 16)
            .frame(height: 14)
            .id(upcoming)
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.25), value: upcoming)
    }

    private var compactProgressBar: some View {
        GeometryReader { geo in
            let duration = max(1, music.track.duration)
            let progress = max(0, min(1, music.livePosition / duration))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.14))
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [music.artworkAccentColor, music.artworkAccentColor.opacity(0.7)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(4, geo.size.width * CGFloat(progress)))
                    .shadow(color: music.artworkAccentColor.opacity(0.55), radius: 3)
            }
        }
        .frame(height: 2.2)
    }

    // MARK: - Live Activity Timer & Pinned Event Strips

    private func compactTimerStrip(_ timer: FocusTimer) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 6) {
                Image(systemName: timer.isPomodoro ? "flame.fill" : "timer")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(timer.color.color)
                Text(timer.label)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.9))
                    .lineLimit(1)
                Spacer()
                if timerService.runningTimers.count > 1 {
                    Text("+\(timerService.runningTimers.count - 1)")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            .padding(.horizontal, 18)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.14))
                    Capsule()
                        .fill(timer.color.color)
                        .frame(width: max(6, geo.size.width * CGFloat(1.0 - timer.progress)))
                        .shadow(color: timer.color.color.opacity(0.6), radius: 3)
                        .animation(.linear(duration: 0.45), value: timer.progress)
                }
            }
            .frame(height: 2.5)
            .padding(.horizontal, 18)
            .padding(.bottom, 4)
        }
    }

    private func compactEventStrip(_ event: CountdownEvent) -> some View {
        HStack(spacing: 6) {
            Text(event.emoji)
                .font(.system(size: 11))
            Text(event.title)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.88))
                .lineLimit(1)
            Text("·")
                .foregroundColor(.white.opacity(0.35))
            Text(event.daysLabel)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(event.color.color)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 5)
        .frame(height: 22)
    }

    private func compactMarketStrip(_ item: MarketWatchItem) -> some View {
        HStack(spacing: 6) {
            Image(systemName: item.isPositive ? "arrow.up.right" : "arrow.down.right")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(item.trendColor)
            Text(item.displayName)
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.68))
                .lineLimit(1)
            Text("·")
                .foregroundColor(.white.opacity(0.32))
            Text(item.formattedPrice)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(.white.opacity(0.95))
                .contentTransition(.numericText())
            Text(item.formattedChange)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundColor(item.trendColor)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 5)
        .frame(height: 22)
    }

    private var activeDisplayLine: String {
        if let current = lyrics.currentLine, !current.text.isEmpty {
            return current.text
        }
        if case .loading = lyrics.status {
            return "\(music.track.title) · Loading lyrics…"
        }
        if !music.track.artist.isEmpty {
            return "\(music.track.title) — \(music.track.artist)"
        }
        return music.track.title
    }

    private var secondaryDisplayLine: String {
        if let next = lyrics.nextLine, !next.text.isEmpty {
            return next.text
        }
        if let first = lyrics.lines.first, lyrics.activeLineIndex == nil {
            return first.text
        }
        return music.track.artist.isEmpty ? "Apple Music" : "\(music.track.title) · \(music.track.artist)"
    }
}
