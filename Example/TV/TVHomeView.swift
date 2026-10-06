import PlayerControls
import SwiftUI

/// The episode page of the fictional Kinoro app: Play opens the custom controls over the
/// generated backdrop; Test Stream plays Apple's HLS example on a real AVPlayer.
struct TVHomeView: View {
    private enum Playback: String, Identifiable {
        case episode
        case stream
        var id: String { rawValue }
    }

    @State private var playback: Playback?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            CinematicBackdrop()
            LinearGradient(
                colors: [Color.black.opacity(0.9), Color.black.opacity(0.45), Color.clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 22) {
                Text(DemoContent.brand)
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .tracking(8)
                    .foregroundStyle(Color(red: 0.35, green: 0.95, blue: 0.7))
                Text(DemoContent.showTitle)
                    .font(.system(size: 84, weight: .heavy))
                Text(DemoContent.episodeLine)
                    .font(.system(size: 32, weight: .semibold))
                Text(DemoContent.metadata)
                    .font(.system(size: 24))
                    .foregroundStyle(Color.white.opacity(0.7))
                Text(DemoContent.synopsis)
                    .font(.system(size: 28))
                    .foregroundStyle(Color.white.opacity(0.85))
                    .lineLimit(3)
                    .frame(maxWidth: 960, alignment: .leading)
                HStack(spacing: 30) {
                    Button {
                        playback = .episode
                    } label: {
                        Label("Play", systemImage: "play.fill")
                    }
                    Button {
                        playback = .stream
                    } label: {
                        Label("Test Stream", systemImage: "antenna.radiowaves.left.and.right")
                    }
                }
                .padding(.top, 12)
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 90)
            .padding(.bottom, 90)
        }
        .fullScreenCover(item: $playback) { playback in
            TVPlayerScreen(source: playback == .episode ? .episode : .stream) {
                self.playback = nil
            }
        }
    }
}

/// A full-screen player. The model is created once the screen appears, so re-renders of the
/// presenting view never create (and start) a second player.
struct TVPlayerScreen: View {
    enum Source {
        case episode
        case stream
    }

    let source: Source
    let onDismiss: () -> Void
    @State private var model: PlayerModel?

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()
            if let model {
                PlayerView(model: model, onDismiss: onDismiss) {
                    CinematicBackdrop()
                }
            }
        }
        .onAppear {
            guard model == nil else { return }
            let created: PlayerModel
            switch source {
            case .episode:
                created = DemoContent.previewModel(position: 0, isPlaying: true, simulatesPlayback: true)
            case .stream:
                created = DemoContent.streamModel()
            }
            created.play()
            model = created
        }
        .onDisappear {
            model?.pause()
        }
    }
}
