import PlayerControls
import SwiftUI

/// The watch page of the fictional Kinoro app: the player on top, the episode, its chapters and
/// what's next below. In landscape the player fills the screen.
struct WatchView: View {
    let model: PlayerModel
    var onPlayTestStream: (() -> Void)?

    @Environment(\.verticalSizeClass) private var verticalSizeClass

    init(model: PlayerModel, onPlayTestStream: (() -> Void)? = nil) {
        self.model = model
        self.onPlayTestStream = onPlayTestStream
    }

    var body: some View {
        if verticalSizeClass == .compact {
            player
                .ignoresSafeArea()
                .statusBarHidden()
        } else {
            VStack(spacing: 0) {
                player
                    .aspectRatio(16 / 9, contentMode: .fit)
                ScrollView {
                    details
                        .padding(.horizontal, 20)
                        .padding(.vertical, 18)
                }
                // Keep scrolled content from sliding over the player.
                .clipped()
            }
            .background(Color(white: 0.06))
        }
    }

    private var player: some View {
        PlayerView(model: model) {
            CinematicBackdrop()
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(DemoContent.brand + " ORIGINAL")
                .font(.system(size: 12, weight: .black, design: .rounded))
                .tracking(3)
                .foregroundStyle(Color(red: 0.35, green: 0.95, blue: 0.7))
            Text(DemoContent.showTitle)
                .font(.system(size: 28, weight: .heavy))
            Text(DemoContent.episodeLine)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.85))
            Text(DemoContent.metadata)
                .font(.system(size: 13))
                .foregroundStyle(Color.white.opacity(0.6))
            Text(DemoContent.synopsis)
                .font(.system(size: 15))
                .foregroundStyle(Color.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)

            if let onPlayTestStream {
                Button(action: onPlayTestStream) {
                    Label("Play Apple's HLS test stream", systemImage: "antenna.radiowaves.left.and.right")
                        .font(.system(size: 14, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .tint(Color(red: 0.35, green: 0.95, blue: 0.7))
            }

            Text("Chapters")
                .font(.system(size: 18, weight: .bold))
                .padding(.top, 8)
            VStack(spacing: 0) {
                ForEach(DemoContent.chapters) { chapter in
                    chapterRow(chapter)
                    if chapter.id != DemoContent.chapters.last?.id {
                        Divider().overlay(Color.white.opacity(0.08))
                    }
                }
            }
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            Text("Up Next")
                .font(.system(size: 18, weight: .bold))
                .padding(.top, 8)
            ForEach(Array(DemoContent.upNext.enumerated()), id: \.offset) { index, episode in
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hue: 0.48 + Double(index) * 0.06, saturation: 0.6, brightness: 0.45), Color(white: 0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 112, height: 63)
                        .overlay {
                            Image(systemName: "play.fill")
                                .foregroundStyle(Color.white.opacity(0.8))
                        }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(episode.title)
                            .font(.system(size: 15, weight: .semibold))
                        Text(episode.detail)
                            .font(.system(size: 13))
                            .foregroundStyle(Color.white.opacity(0.6))
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .foregroundStyle(Color.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chapterRow(_ chapter: Chapter) -> some View {
        let isCurrent = model.currentChapter?.id == chapter.id
        return Button {
            model.seek(to: chapter.start)
            model.play()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isCurrent ? "waveform" : "play.circle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isCurrent ? Color(red: 0.35, green: 0.95, blue: 0.7) : Color.white.opacity(0.6))
                    .frame(width: 22)
                Text(chapter.title)
                    .font(.system(size: 15, weight: isCurrent ? .bold : .regular))
                Spacer(minLength: 0)
                Text(PlaybackTimeFormatter.string(from: chapter.start, reference: model.duration))
                    .font(.system(size: 13).monospacedDigit())
                    .foregroundStyle(Color.white.opacity(0.6))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
