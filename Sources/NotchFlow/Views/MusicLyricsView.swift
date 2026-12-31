import SwiftUI

struct MusicLyricsView: View {
    @ObservedObject var music: AppleMusicService
    @ObservedObject var universalMedia: UniversalMediaService
    @ObservedObject var lyrics: LyricsService

    @State private var isScrubbing = false
    @State private var scrubPosition: TimeInterval = 0
    @State private var artTiltX: Double = 0
    @State private var artTiltY: Double = 0
    @State private var preferAppleMusicDeck = false
    @Namespace private var sourceSwitchNS

    private var hasActiveExternalAudio: Bool {
        !music.track.isPlaying && universalMedia.externalMedia.isActive
    }

    private var showingExternalAudio: Bool {
        hasActiveExternalAudio && !preferAppleMusicDeck
    }

    var body: some View {
        VStack(spacing: 8) {
            if hasActiveExternalAudio {
                sourceSwitcherBar(universalMedia.externalMedia)
                    .padding(.horizontal, 16)
                    .padding(.top, 2)
            }

            if showingExternalAudio {
                externalMediaDeck(universalMedia.externalMedia)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                    .transition(.liquidMorph)
            } else {
                HStack(spacing: 14) {
                    // Left column: Apple Music Player
                    playerColumn
                        .frame(width: 248)
                        .choreographedStage(0)

                    // Fading prismatic optical filament divider
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    .clear,
                                    Color(red: 0.62, green: 0.89, blue: 1.0).opacity(0.24),
                                    Color.white.opacity(0.14),
                                    .clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 1)
                        .padding(.vertical, 8)

                    // Right column: Real-time synced karaoke lyrics
                    lyricsColumn
                        .frame(maxWidth: .infinity)
                        .choreographedStage(1)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .transition(.liquidMorph)
            }
        }
        .animation(NotchSpring.snappy, value: showingExternalAudio)
        .onChange(of: universalMedia.externalMedia.isActive) { _, isActive in
            if !isActive {
                preferAppleMusicDeck = false
            }
        }
        .onChange(of: music.track.isPlaying) { _, isPlaying in
            if isPlaying {
                preferAppleMusicDeck = false
            }
        }
    }

    // MARK: - Liquid Glass Audio Source Switcher (External Media <-> Paused Apple Music)

    private func sourceSwitcherBar(_ ext: ExternalMediaInfo) -> some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                // External Media pill (YouTube / Dia / Spotify / Browser)
                let extSelected = !preferAppleMusicDeck
                Button(action: {
                    withAnimation(NotchSpring.snappy) {
                        preferAppleMusicDeck = false
                    }
                }) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(ext.isPlaying ? ext.source.accentColor : Color.white.opacity(0.45))
                            .frame(width: 5.5, height: 5.5)
                        Text(ext.source.displayName)
                            .font(.system(size: 10.5, weight: extSelected ? .semibold : .medium, design: .rounded))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .foregroundColor(extSelected ? .white : .white.opacity(0.60))
                    .background {
                        if extSelected {
                            Capsule()
                                .fill(Color.white.opacity(0.16))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            LinearGradient(
                                                colors: [Color.white.opacity(0.36), Color.white.opacity(0.09)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            ),
                                            lineWidth: 0.8
                                        )
                                )
                                .matchedGeometryEffect(id: "musicSourcePill", in: sourceSwitchNS)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.96))

                // Apple Music pill (always accessible even while YouTube/other media plays)
                let appleSelected = preferAppleMusicDeck
                Button(action: {
                    withAnimation(NotchSpring.snappy) {
                        preferAppleMusicDeck = true
                    }
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "music.note")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(appleSelected ? .pink : .white.opacity(0.60))
                        Text(music.track.hasTrack ? "Apple Music · Paused" : "Apple Music")
                            .font(.system(size: 10.5, weight: appleSelected ? .semibold : .medium, design: .rounded))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .foregroundColor(appleSelected ? .white : .white.opacity(0.60))
                    .background {
                        if appleSelected {
                            Capsule()
                                .fill(Color.white.opacity(0.16))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            LinearGradient(
                                                colors: [Color.white.opacity(0.36), Color.white.opacity(0.09)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            ),
                                            lineWidth: 0.8
                                        )
                                )
                                .matchedGeometryEffect(id: "musicSourcePill", in: sourceSwitchNS)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.96))
            }
            .padding(2.5)
            .background(
                ZStack {
                    Capsule().fill(Color.black.opacity(0.30))
                    Capsule().fill(.ultraThinMaterial)
                }
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.20), Color.white.opacity(0.06)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.8
                    )
            )

            Spacer()

            // Quick 1-click resume button when Apple Music has a paused track
            if music.track.hasTrack && !music.track.isPlaying {
                Button(action: {
                    withAnimation(NotchSpring.snappy) {
                        preferAppleMusicDeck = true
                    }
                    music.play()
                }) {
                    MetalFx(preset: .chromatic, variant: .button, strength: 0.88, innerShadow: true) {
                        HStack(spacing: 4.5) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 8.5, weight: .bold))
                            Text("Resume Apple Music")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .foregroundColor(.black.opacity(0.92))
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                .magneticHover(strength: 2.2)
                .help("Switch back and resume \(music.track.title)")
            }
        }
    }

    // MARK: - Universal Audio Control Deck (Spotify / YouTube / Browser / System Audio)

    private func externalMediaDeck(_ ext: ExternalMediaInfo) -> some View {
        let extColor = ext.source.accentColor

        return HStack(spacing: 14) {
            // Left: Artwork / Moving Playing Orb + Transport Controls
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 12) {
                    ZStack {
                        if let artwork = ext.artwork {
                            Image(nsImage: artwork)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 68, height: 68)
                                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                .shadow(color: extColor.opacity(ext.isPlaying ? 0.40 : 0.12), radius: 10, y: 3)
                        } else {
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [extColor.opacity(0.28), Color.black.opacity(0.45)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 68, height: 68)
                                .overlay(
                                    PlayingSymbolOrb(
                                        icon: ext.source.badgeIcon,
                                        color: extColor,
                                        isPlaying: ext.isPlaying,
                                        size: 40
                                    )
                                )
                        }
                    }
                    .onTapGesture {
                        universalMedia.openCurrentSourceApp()
                    }
                    .help("Open \(ext.source.displayName)")

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 5) {
                            Image(systemName: ext.source.badgeIcon)
                                .font(.system(size: 9.5, weight: .bold))
                            Text(ext.source.displayName)
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                        }
                        .foregroundColor(.white.opacity(0.88))
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 2.5)
                        .background(Color.white.opacity(0.10))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7))
                        .clipShape(Capsule())

                        Text(ext.title.isEmpty ? "Playing Sound" : ext.title)
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .lineLimit(2)

                        if !ext.subtitle.isEmpty {
                            Text(ext.subtitle)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.white.opacity(0.62))
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }

                // Spotify / Known-Duration Progress Bar
                if ext.duration > 0 {
                    VStack(spacing: 4) {
                        GeometryReader { geo in
                            let width = max(1, geo.size.width)
                            let progress = max(0, min(1, ext.position / max(1, ext.duration)))
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.16))
                                    .frame(height: 5)
                                Capsule()
                                    .fill(Color.white.opacity(0.92))
                                    .frame(width: width * progress, height: 5)
                            }
                            .frame(height: 14)
                            .contentShape(Rectangle())
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onEnded { value in
                                        guard ext.canSeek else { return }
                                        let ratio = max(0, min(1, value.location.x / width))
                                        universalMedia.seekSpotify(to: Double(ratio) * ext.duration)
                                    }
                            )
                        }
                        .frame(height: 14)

                        HStack {
                            Text(formatTime(ext.position))
                            Spacer()
                            Text(formatTime(ext.duration))
                        }
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.48))
                    }
                }

                // Universal Transport Controls
                HStack(spacing: 24) {
                    Spacer()

                    Button(action: { universalMedia.previousTrack() }) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white.opacity(0.90))
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.88))

                    Button(action: { universalMedia.togglePlayPause() }) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.95))
                                .frame(width: 42, height: 42)
                                .shadow(color: Color.black.opacity(0.32), radius: 8, y: 2)
                            Image(systemName: ext.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(.black)
                                .offset(x: ext.isPlaying ? 0 : 1)
                                .contentTransition(.symbolEffect(.replace))
                        }
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.90))

                    Button(action: { universalMedia.nextTrack() }) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white.opacity(0.90))
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.88))

                    Spacer()
                }
                .padding(.top, 2)

                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(width: 318)
            .liquidGlassSurface(cornerRadius: 14, tint: .white, tintOpacity: 0.055, elevated: true)

            // Right: Live Audio Waveform Stage + Paused Apple Music Quick Resume Card
            VStack(spacing: 10) {
                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    AudioVisualizerView(isPlaying: ext.isPlaying, barColor: extColor)
                        .scaleEffect(1.65)
                }
                .frame(height: 30)

                Text(ext.isPlaying ? "Live Audio Active" : "Playback Paused")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.92))

                Text("Controlling \(ext.source.displayName) directly from your notch")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.50))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)

                // If Apple Music has a paused song, show an instant switch/resume mini-card
                if music.track.hasTrack {
                    HStack(spacing: 9) {
                        if let art = music.track.artwork {
                            Image(nsImage: art)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 32, height: 32)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        } else {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.white.opacity(0.10))
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Image(systemName: "music.note")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.pink)
                                )
                        }

                        VStack(alignment: .leading, spacing: 1.5) {
                            Text(music.track.title)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.92))
                                .lineLimit(1)
                            Text("Apple Music · \(music.track.artist)")
                                .font(.system(size: 9.5))
                                .foregroundColor(.white.opacity(0.52))
                                .lineLimit(1)
                        }

                        Spacer(minLength: 4)

                        Button(action: {
                            withAnimation(NotchSpring.snappy) {
                                preferAppleMusicDeck = true
                            }
                            music.play()
                        }) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 10, weight: .bold))
                                .frame(width: 26, height: 26)
                                .background(Color.white.opacity(0.92))
                                .foregroundColor(.black)
                                .clipShape(Circle())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.90))
                        .help("Resume \(music.track.title) in Apple Music")
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .liquidGlassSurface(cornerRadius: 11, tint: .white, tintOpacity: 0.05)
                    .padding(.horizontal, 10)
                    .onTapGesture {
                        withAnimation(NotchSpring.snappy) {
                            preferAppleMusicDeck = true
                        }
                    }
                } else {
                    HStack(spacing: 8) {
                        Button(action: { universalMedia.openCurrentSourceApp() }) {
                            Label("Open Source", systemImage: "arrow.up.forward.app")
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5.5)
                                .background(Color.white.opacity(0.12))
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75))
                                .foregroundColor(.white.opacity(0.92))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.96))

                        Button(action: {
                            withAnimation(NotchSpring.snappy) {
                                preferAppleMusicDeck = true
                            }
                        }) {
                            Label("Apple Music", systemImage: "music.note")
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5.5)
                                .background(Color.white.opacity(0.08))
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75))
                                .foregroundColor(.white.opacity(0.85))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.96))
                    }
                }

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .liquidGlassSurface(cornerRadius: 14, tint: .white, tintOpacity: 0.04)
        }
    }

    private var accent: Color {
        music.artworkAccentColor
    }

    // MARK: - Player Column

    private var playerColumn: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Artwork & Track Metadata
            HStack(spacing: 12) {
                ZStack {
                    if let artwork = music.track.artwork {
                        Image(nsImage: artwork)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 68, height: 68)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [
                                                Color(red: 0.78, green: 0.94, blue: 1.0).opacity(0.48),
                                                Color.white.opacity(0.12),
                                                accent.opacity(0.35)
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 1.0
                                    )
                            )
                            .shadow(color: accent.opacity(music.track.isPlaying ? 0.45 : 0.16), radius: 12, x: 0, y: 4)
                            .scaleEffect(music.track.isPlaying ? 1.0 : 0.94)
                            .animation(.spring(response: 0.38, dampingFraction: 0.74), value: music.track.isPlaying)
                    } else {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [accent.opacity(0.38), Color(red: 0.08, green: 0.12, blue: 0.24).opacity(0.85)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 68, height: 68)
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [Color(red: 0.74, green: 0.92, blue: 1.0).opacity(0.38), Color.white.opacity(0.08)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 1.0
                                    )
                            )
                            .overlay(
                                Image(systemName: "music.note")
                                    .font(.system(size: 25, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.88))
                            )
                    }
                }
                .rotation3DEffect(.degrees(artTiltX), axis: (x: 1, y: 0, z: 0))
                .rotation3DEffect(.degrees(artTiltY), axis: (x: 0, y: 1, z: 0))
                .animation(.spring(response: 0.28, dampingFraction: 0.72), value: artTiltX)
                .animation(.spring(response: 0.28, dampingFraction: 0.72), value: artTiltY)
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let pt):
                        let nx = max(-1, min(1, (pt.x / 34.0) - 1.0))
                        let ny = max(-1, min(1, (pt.y / 34.0) - 1.0))
                        artTiltY = Double(nx) * 11.0
                        artTiltX = Double(-ny) * 11.0
                    case .ended:
                        artTiltX = 0
                        artTiltY = 0
                    }
                }
                .onTapGesture {
                    music.openAppleMusic()
                }
                .help("Open Apple Music")

                VStack(alignment: .leading, spacing: 3) {
                    Text(music.track.title)
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(2)

                    Text(music.track.artist)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.72))
                        .lineLimit(1)

                    if !music.track.album.isEmpty {
                        Text(music.track.album)
                            .font(.system(size: 10.5))
                            .foregroundColor(Color(red: 0.72, green: 0.88, blue: 1.0).opacity(0.48))
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }

            // Optical Laser Progress Scrubber with Luminous Playhead Orb
            VStack(spacing: 4) {
                GeometryReader { geo in
                    let width = max(1, geo.size.width)
                    let duration = max(1, music.track.duration)
                    let current = isScrubbing ? scrubPosition : music.livePosition
                    let progress = max(0, min(1, current / duration))
                    let fillW = max(5, width * progress)

                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color(red: 0.02, green: 0.04, blue: 0.08).opacity(0.65))
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.6))
                            .frame(height: isScrubbing ? 6.5 : 5)

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [accent, Color(red: 0.76, green: 0.94, blue: 1.0).opacity(0.95)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: fillW, height: isScrubbing ? 6.5 : 5)
                            .shadow(color: accent.opacity(0.55), radius: 5)

                        // Luminous specular playhead orb
                        if music.track.hasTrack {
                            Circle()
                                .fill(Color.white)
                                .frame(width: isScrubbing ? 11 : 8, height: isScrubbing ? 11 : 8)
                                .shadow(color: accent.opacity(0.85), radius: isScrubbing ? 6 : 3)
                                .offset(x: max(0, min(width - (isScrubbing ? 11 : 8), fillW - (isScrubbing ? 5.5 : 4))))
                        }
                    }
                    .frame(height: 14)
                    .contentShape(Rectangle())
                    .animation(NotchSpring.tactile, value: isScrubbing)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                guard music.track.hasTrack, music.track.duration > 0 else { return }
                                isScrubbing = true
                                let ratio = max(0, min(1, value.location.x / width))
                                scrubPosition = Double(ratio) * music.track.duration
                            }
                            .onEnded { value in
                                guard music.track.hasTrack, music.track.duration > 0 else {
                                    isScrubbing = false
                                    return
                                }
                                let ratio = max(0, min(1, value.location.x / width))
                                let target = Double(ratio) * music.track.duration
                                isScrubbing = false
                                music.seek(to: target)
                            }
                    )
                }
                .frame(height: 14)

                HStack {
                    Text(formatTime(isScrubbing ? scrubPosition : music.livePosition))
                    Spacer()
                    Text(formatTime(music.track.duration))
                }
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(Color(red: 0.74, green: 0.88, blue: 1.0).opacity(0.52))
            }

            // Sculpted Titanium-Glass Playback Transport Dock
            HStack {
                Spacer()
                HStack(spacing: 18) {
                    Button(action: { music.previousTrack() }) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.88))
                            .frame(width: 28, height: 28)
                            .contentShape(Circle())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.86))

                    Button(action: {
                        if music.track.hasTrack || music.isMusicRunning {
                            music.togglePlayPause()
                        } else {
                            music.openAppleMusic()
                        }
                    }) {
                        MetalFx(
                            preset: .chromatic,
                            variant: .circle,
                            strength: 0.92,
                            innerShadow: true,
                            paused: !music.track.isPlaying
                        ) {
                            Image(systemName: music.track.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.black.opacity(0.92))
                                .offset(x: music.track.isPlaying ? 0 : 1)
                                .contentTransition(.symbolEffect(.replace))
                                .frame(width: 38, height: 38)
                        }
                        .contentShape(Circle())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.88))

                    Button(action: { music.nextTrack() }) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.88))
                            .frame(width: 28, height: 28)
                            .contentShape(Circle())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.86))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 5)
                .background(Color(red: 0.03, green: 0.045, blue: 0.085).opacity(0.58))
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.72, green: 0.92, blue: 1.0).opacity(0.28),
                                    Color.white.opacity(0.08),
                                    Color(red: 0.66, green: 0.54, blue: 1.0).opacity(0.18)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.85
                        )
                )
                .clipShape(Capsule())
                .borderBeam(
                    size: .line,
                    colorVariant: .colorful,
                    strength: 0.68,
                    active: music.track.isPlaying,
                    isCapsule: true,
                    duration: 4.4
                )
                Spacer()
            }

            // Apple Music App Volume
            HStack(spacing: 8) {
                Image(systemName: "speaker.fill")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.5))

                CustomSliderView(
                    value: Double(music.track.volume) / 100.0,
                    accentColor: accent,
                    leadingIcon: "music.note",
                    onChange: { ratio in
                        music.setMusicVolume(Int(round(ratio * 100)))
                    }
                )
            }

            Spacer(minLength: 0)
        }
        .padding(.top, 4)
        .animation(.easeInOut(duration: 0.5), value: accent)
    }

    // MARK: - Live Synced Lyrics Column

    private var lyricsColumn: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header row with badge and timing offset controls
            HStack(spacing: 6) {
                Image(systemName: "quote.bubble.fill")
                    .font(.system(size: 11))
                    .foregroundColor(accent)

                Text(lyricsHeaderTitle)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))

                Spacer()

                if case .synced = lyrics.status {
                    HStack(spacing: 4) {
                        Button(action: { lyrics.adjustOffset(by: -0.5) }) {
                            Text("-0.5s")
                                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.1))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .help("Delay lyrics by 0.5s")

                        if abs(lyrics.timingOffset) > 0.05 {
                            Button(action: { lyrics.resetOffset() }) {
                                Text(String(format: "%+.1fs", lyrics.timingOffset))
                                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                    .foregroundColor(.pink)
                            }
                            .buttonStyle(.plain)
                            .help("Reset timing offset")
                        }

                        Button(action: { lyrics.adjustOffset(by: 0.5) }) {
                            Text("+0.5s")
                                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.1))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .help("Advance lyrics by 0.5s")
                    }
                    .foregroundColor(.white.opacity(0.75))
                }

                if music.track.hasTrack {
                    Button(action: { lyrics.forceRefetch() }) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.65))
                    }
                    .buttonStyle(.plain)
                    .help("Refetch lyrics from LRCLIB")
                }
            }

            // Lyrics body
            Group {
                switch lyrics.status {
                case .idle:
                    lyricsEmptyView(
                        icon: "music.quarternote.3",
                        title: "Play a song in Apple Music",
                        subtitle: "Real-time synced lyrics will appear automatically"
                    )
                case .loading:
                    VStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                            .colorScheme(.dark)
                        Text("Fetching synced lyrics…")
                            .font(.system(size: 11.5))
                            .foregroundColor(.white.opacity(0.6))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                case .synced:
                    syncedLyricsScrollView
                case .plain:
                    ScrollView(.vertical, showsIndicators: false) {
                        Text(lyrics.plainLyrics ?? "")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.82))
                            .lineSpacing(5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 6)
                    }
                case .notFound:
                    lyricsEmptyView(
                        icon: "text.magnifyingglass",
                        title: "No lyrics found",
                        subtitle: "Not available on LRCLIB or embedded in track"
                    )
                case .error(let message):
                    lyricsEmptyView(
                        icon: "exclamationmark.triangle",
                        title: "Could not load lyrics",
                        subtitle: message
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .liquidGlassSurface(cornerRadius: 14, tint: accent, tintOpacity: 0.08, elevated: false)
        }
        .padding(.top, 4)
    }

    private var syncedLyricsScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 10) {
                    Color.clear.frame(height: 18)

                    ForEach(Array(lyrics.lines.enumerated()), id: \.element.id) { index, line in
                        let isActive = (index == lyrics.activeLineIndex)
                        let distance = abs(index - (lyrics.activeLineIndex ?? 0))
                        let isPast = (lyrics.activeLineIndex ?? -1) > index

                        Button(action: {
                            music.seek(to: line.timestamp)
                        }) {
                            Text(line.text)
                                .font(.system(size: isActive ? 14.5 : 12.5, weight: isActive ? .bold : .medium, design: .rounded))
                                .foregroundColor(
                                    isActive ? .white : (isPast ? .white.opacity(0.30) : .white.opacity(0.56))
                                )
                                .shadow(color: isActive ? accent.opacity(0.65) : .clear, radius: isActive ? 8 : 0)
                                .blur(radius: isActive ? 0 : (distance > 2 ? 0.9 : 0.25))
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .scaleEffect(isActive ? 1.025 : 1.0, anchor: .leading)
                                .animation(.spring(response: 0.32, dampingFraction: 0.80), value: isActive)
                        }
                        .buttonStyle(.plain)
                        .id(line.id)
                    }

                    Color.clear.frame(height: 44)
                }
            }
            .onChange(of: lyrics.activeLineIndex) { _, newIndex in
                guard let idx = newIndex, lyrics.lines.indices.contains(idx) else { return }
                let targetID = lyrics.lines[idx].id
                withAnimation(.easeInOut(duration: 0.35)) {
                    proxy.scrollTo(targetID, anchor: .center)
                }
            }
        }
    }

    private func lyricsEmptyView(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundColor(.white.opacity(0.35))
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.75))
            Text(subtitle)
                .font(.system(size: 10.5))
                .foregroundColor(.white.opacity(0.45))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 12)
    }

    private var lyricsHeaderTitle: String {
        switch lyrics.status {
        case .synced(let source): return "Live Lyrics · \(source)"
        case .plain(let source): return "Lyrics (Unsynced) · \(source)"
        case .loading: return "Live Lyrics"
        case .idle, .notFound, .error: return "Real-Time Lyrics"
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        let mins = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
