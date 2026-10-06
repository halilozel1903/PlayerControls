import Foundation
import PlayerControls
import SwiftUI

/// Scenes used by CI to capture the README screenshots.
/// Launch with `-screenshot <scene>`; normal launches are unaffected.
enum ScreenshotScene: String, CaseIterable {
    /// Playing at 23:41 with the controls up and chapter marks on the scrubber.
    case playing
    /// Scrubbing ahead to 31:12 with the thumbnail bubble.
    case scrubbing
    /// In the opening titles with only the Skip Intro button on screen (focused on tvOS).
    case skipintro
    /// The subtitles and audio panel open.
    case subtitles

    static var current: ScreenshotScene? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-screenshot"), arguments.indices.contains(index + 1) else {
            return nil
        }
        return ScreenshotScene(rawValue: arguments[index + 1])
    }

    /// The player state of the scene, on the preview engine with fixed times and controls that
    /// never hide, so every capture is the same.
    @MainActor
    func makeModel(compactSubtitle: Bool = false) -> PlayerModel {
        switch self {
        case .playing:
            return DemoContent.previewModel(position: 1_421, isPlaying: true, configuration: .alwaysVisible, compactSubtitle: compactSubtitle)
        case .scrubbing:
            let model = DemoContent.previewModel(position: 1_421, isPlaying: true, configuration: .alwaysVisible, compactSubtitle: compactSubtitle)
            model.scrub(to: 1_872, snapTolerance: 0)
            return model
        case .skipintro:
            let model = DemoContent.previewModel(position: 62, isPlaying: true, configuration: .alwaysVisible, compactSubtitle: compactSubtitle)
            model.hideControls()
            return model
        case .subtitles:
            let model = DemoContent.previewModel(position: 1_421, isPlaying: true, configuration: .alwaysVisible, compactSubtitle: compactSubtitle)
            model.selectSubtitle("sub-en-sdh")
            model.presentTrackPanel()
            return model
        }
    }
}

extension View {
    /// Tells scripts/screenshots.sh that the scene is on screen by writing `tmp/screenshot-ready`
    /// into the app container, once the first frames (and the thumbnail) had time to render.
    func signalsScreenshotReady(_ scene: ScreenshotScene) -> some View {
        task {
            try? await Task.sleep(for: .seconds(2))
            let marker = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("screenshot-ready")
            try? scene.rawValue.write(to: marker, atomically: true, encoding: .utf8)
        }
    }
}
