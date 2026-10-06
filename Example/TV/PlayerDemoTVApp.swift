import PlayerControls
import SwiftUI

@main
struct PlayerDemoTVApp: App {
    var body: some Scene {
        WindowGroup {
            Group {
                if let scene = ScreenshotScene.current {
                    TVScreenshotView(scene: scene)
                } else {
                    TVHomeView()
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}

/// One player scene for the README, on the preview engine.
struct TVScreenshotView: View {
    let scene: ScreenshotScene
    @State private var model: PlayerModel

    init(scene: ScreenshotScene) {
        self.scene = scene
        _model = State(initialValue: scene.makeModel())
    }

    var body: some View {
        PlayerView(model: model) {
            CinematicBackdrop()
        }
        .signalsScreenshotReady(scene)
    }
}
