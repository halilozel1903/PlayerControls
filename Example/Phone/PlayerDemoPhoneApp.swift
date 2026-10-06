import AVFoundation
import PlayerControls
import SwiftUI

@main
struct PlayerDemoPhoneApp: App {
    init() {
        // Play sound even with the ring/silent switch set to silent, like every video app.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let scene = ScreenshotScene.current {
                    PhoneScreenshotView(scene: scene)
                } else {
                    PhoneLiveView()
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}

/// One scene for the README, on the preview engine.
struct PhoneScreenshotView: View {
    let scene: ScreenshotScene
    @State private var model: PlayerModel

    init(scene: ScreenshotScene) {
        self.scene = scene
        _model = State(initialValue: scene.makeModel(compactSubtitle: true))
    }

    var body: some View {
        WatchView(model: model)
            .signalsScreenshotReady(scene)
    }
}

/// The normal launch: the episode on the preview engine, ticking in real time.
struct PhoneLiveView: View {
    @State private var model: PlayerModel?
    @State private var streamModel: PlayerModel?

    var body: some View {
        ZStack {
            Color(white: 0.06)
                .ignoresSafeArea()
            if let model {
                WatchView(model: model) {
                    model.pause()
                    let stream = DemoContent.streamModel()
                    stream.play()
                    streamModel = stream
                }
            }
        }
        .onAppear {
            guard model == nil else { return }
            model = DemoContent.previewModel(position: 0, isPlaying: false, simulatesPlayback: true, compactSubtitle: true)
        }
        .fullScreenCover(item: $streamModel) { stream in
            PlayerView(model: stream, onDismiss: {
                stream.pause()
                streamModel = nil
            }) {
                Color.black
            }
            .onDisappear {
                stream.pause()
            }
        }
    }
}
