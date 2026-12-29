import SwiftUI

struct CompactNotchView: View {
    @ObservedObject var state: NotchState
    @ObservedObject var music: AppleMusicService
    @ObservedObject var lyrics: LyricsService
    @ObservedObject var shelf: FileShelfService
    @ObservedObject var utilities: DisplayUtilitiesService

    var body: some View {
        VStack(spacing: 0) {
            // Top bar split around the physical MacBook Pro camera notch
            HStack(spacing: 0) {
                // Left wing: Album Art / Keep Awake / Idle dot
                HStack(spacing: 6) {
                    if music.track.hasTrack {
                        if let art = music.track.artwork {
                            Image(nsImage: art)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 21, height: 21)
                                .clipShape(RoundedRectangle(cornerRadius: 5.5, style: .continuous))
                                .shadow(color: Color.pink.opacity(music.track.isPlaying ? 0.45 : 0.1), radius: 4)
                                .scaleEffect(music.track.isPlaying ? 1.0 : 0.92)
                                .animation(.spring(response: 0.3, dampingFraction: 0.75), value: music.track.isPlaying)
                        } else {
                            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                .fill(Color.pink.opacity(0.35))
                                .frame(width: 21, height: 21)
                                .overlay(
                                    Image(systemName: "music.note")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.pink)
                                )
                        }
                    } else if utilities.isKeepAwakeEnabled {
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.system(size: 11))
                            .foregroundColor(.orange)
                    } else {
                        Circle()
                            .fill(Color.white.opacity(0.22))
                            .frame(width: 6, height: 6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 10)

                // Center physical notch clearance
                Color.clear
                    .frame(width: max(state.notchWidth - 16, 150), height: state.notchHeight)

                // Right wing: Live Audio Visualizer or Shelf Count
                HStack(spacing: 6) {
                    if music.track.hasTrack {
                        AudioVisualizerView(
                            isPlaying: music.track.isPlaying,
                            barColor: .pink
                        )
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
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 10)
            }
            .frame(height: state.notchHeight)

            // Always-on iPhone Dynamic Island Live Lyrics strip
            if state.shouldShowCompactLyricBar {
                VStack(spacing: 2) {
                    liveLyricPrimaryRow

                    if state.liveLyricsStyle == .twoLineKaraoke {
                        liveLyricSecondaryRow
                    }

                    // Sleek 2pt live playback progress hairline along bottom of Dynamic Island
                    compactProgressBar
                        .padding(.horizontal, 18)
                        .padding(.top, 2)
                        .padding(.bottom, 4)
                }
                .padding(.horizontal, 10)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 10)
        .contentShape(Rectangle())
        .onTapGesture {
            state.expand(tab: music.track.hasTrack ? .music : state.activeTab)
        }
    }

    @ViewBuilder
    private var liveLyricPrimaryRow: some View {
        let primaryText = activeDisplayLine
        let transitionID = lyrics.currentLine?.id.uuidString ?? "\(music.track.persistentID)_\(primaryText)"

        HStack(spacing: 6) {
            Image(systemName: music.track.isPlaying ? "music.mic" : "pause.circle.fill")
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(music.track.isPlaying ? .pink : .white.opacity(0.45))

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
                            colors: [.pink, .purple.opacity(0.9)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(4, geo.size.width * CGFloat(progress)))
            }
        }
        .frame(height: 2.2)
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
