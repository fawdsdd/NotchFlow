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
                // Left wing
                HStack(spacing: 6) {
                    if music.track.hasTrack {
                        if let art = music.track.artwork {
                            Image(nsImage: art)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 20, height: 20)
                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        } else {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Color.pink.opacity(0.35))
                                .frame(width: 20, height: 20)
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

                // Right wing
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

            // Live real-time synced lyric ticker right beneath the notch
            if state.shouldShowCompactLyricBar, let current = lyrics.currentLine {
                HStack(spacing: 6) {
                    Image(systemName: "music.mic")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(.pink.opacity(0.9))

                    Text(current.text)
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.94))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .id(current.id)
                        .transition(
                            .asymmetric(
                                insertion: .move(edge: .bottom).combined(with: .opacity),
                                removal: .move(edge: .top).combined(with: .opacity)
                            )
                        )
                }
                .padding(.horizontal, 18)
                .frame(height: 26)
                .animation(.easeInOut(duration: 0.25), value: current.id)
            }
        }
        .padding(.horizontal, 12)
        .contentShape(Rectangle())
        .onTapGesture {
            state.expand(tab: music.track.hasTrack ? .music : state.activeTab)
        }
    }
}
