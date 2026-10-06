@preconcurrency import AVFoundation
import SwiftUI
import UIKit

/// A complete player: the video surface with `PlayerControlsView` on top.
///
/// With an `AVPlayerPlaybackEngine` the surface is an `AVPlayerLayer`. With any other engine (the
/// preview engine, for example) the `backdrop` you pass is shown instead, such as a poster image.
///
/// ```swift
/// PlayerView(model: model) {
///     Image("poster").resizable().scaledToFill()
/// }
/// ```
public struct PlayerView<Backdrop: View>: View {
    private let model: PlayerModel
    private let onDismiss: (() -> Void)?
    private let videoGravity: AVLayerVideoGravity
    private let backdrop: Backdrop

    /// - Parameters:
    ///   - model: The player state.
    ///   - videoGravity: How the video fills the view.
    ///   - onDismiss: Shows a close button (iOS) or handles Menu (tvOS); see `PlayerControlsView`.
    ///   - backdrop: Shown when the engine has no `AVPlayer`.
    public init(
        model: PlayerModel,
        videoGravity: AVLayerVideoGravity = .resizeAspect,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder backdrop: () -> Backdrop
    ) {
        self.model = model
        self.videoGravity = videoGravity
        self.onDismiss = onDismiss
        self.backdrop = backdrop()
    }

    public var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()
            if let player = model.avPlayer {
                VideoSurface(player: player, videoGravity: videoGravity)
                    .ignoresSafeArea()
            } else {
                backdrop
            }
            PlayerControlsView(model: model, onDismiss: onDismiss)
        }
    }
}

extension PlayerView where Backdrop == Color {
    /// A player on a black backdrop.
    ///
    /// There is deliberately no `onDismiss` here: a trailing backdrop closure could otherwise be
    /// read as the dismiss action. Pass both to the main initializer instead:
    /// `PlayerView(model: model, onDismiss: close) { Color.black }`.
    public init(model: PlayerModel, videoGravity: AVLayerVideoGravity = .resizeAspect) {
        self.init(model: model, videoGravity: videoGravity, onDismiss: nil) {
            Color.black
        }
    }
}

/// An `AVPlayerLayer` as a SwiftUI view, without any system controls.
public struct VideoSurface: UIViewRepresentable {
    public var player: AVPlayer
    public var videoGravity: AVLayerVideoGravity

    public init(player: AVPlayer, videoGravity: AVLayerVideoGravity = .resizeAspect) {
        self.player = player
        self.videoGravity = videoGravity
    }

    public func makeUIView(context: Context) -> PlayerLayerView {
        let view = PlayerLayerView()
        view.backgroundColor = .black
        view.playerLayer.player = player
        view.playerLayer.videoGravity = videoGravity
        return view
    }

    public func updateUIView(_ view: PlayerLayerView, context: Context) {
        if view.playerLayer.player !== player {
            view.playerLayer.player = player
        }
        view.playerLayer.videoGravity = videoGravity
    }

    /// A view backed by an `AVPlayerLayer`, so the layer resizes with the view.
    public final class PlayerLayerView: UIView {
        public override class var layerClass: AnyClass { AVPlayerLayer.self }

        public var playerLayer: AVPlayerLayer {
            // layerClass guarantees the type.
            layer as! AVPlayerLayer
        }
    }
}

// MARK: - Modifier

extension View {
    /// Puts `PlayerControlsView` for `model` over this view, typically your own video surface.
    public func playerControls(_ model: PlayerModel, onDismiss: (() -> Void)? = nil) -> some View {
        overlay {
            PlayerControlsView(model: model, onDismiss: onDismiss)
        }
    }

    /// Puts the controls over this view for an existing `AVPlayer`. The model is created once,
    /// when the view appears, and lives as long as the view.
    ///
    /// ```swift
    /// VideoSurface(player: player)
    ///     .playerControls(player: player, title: "Northern Signal", chapters: chapters)
    /// ```
    public func playerControls(
        player: AVPlayer,
        title: String,
        subtitle: String? = nil,
        chapters: [Chapter] = [],
        skipWindows: [SkipWindow] = [],
        thumbnails: (any ThumbnailProvider)? = nil,
        configuration: PlayerControlsConfiguration = .standard,
        onDismiss: (() -> Void)? = nil
    ) -> some View {
        modifier(
            AVPlayerControlsModifier(
                player: player,
                title: title,
                subtitle: subtitle,
                chapters: chapters,
                skipWindows: skipWindows,
                thumbnails: thumbnails,
                configuration: configuration,
                onDismiss: onDismiss
            )
        )
    }
}

private struct AVPlayerControlsModifier: ViewModifier {
    let player: AVPlayer
    let title: String
    let subtitle: String?
    let chapters: [Chapter]
    let skipWindows: [SkipWindow]
    let thumbnails: (any ThumbnailProvider)?
    let configuration: PlayerControlsConfiguration
    let onDismiss: (() -> Void)?

    @State private var model: PlayerModel?

    func body(content: Content) -> some View {
        content
            .overlay {
                if let model {
                    PlayerControlsView(model: model, onDismiss: onDismiss)
                }
            }
            .onAppear {
                if model == nil {
                    model = PlayerModel(
                        player: player,
                        title: title,
                        subtitle: subtitle,
                        chapters: chapters,
                        skipWindows: skipWindows,
                        thumbnails: thumbnails,
                        configuration: configuration
                    )
                }
            }
            .onChange(of: title) {
                model?.title = title
            }
            .onChange(of: subtitle) {
                model?.subtitle = subtitle
            }
            .onChange(of: chapters) {
                model?.chapters = chapters
            }
            .onChange(of: skipWindows) {
                model?.skipWindows = skipWindows
            }
    }
}
