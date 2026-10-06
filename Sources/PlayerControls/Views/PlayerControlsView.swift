import SwiftUI

/// The focusable elements of the controls, for the tvOS focus engine.
enum ControlFocus: Hashable {
    case wake
    case scrubber
    case skip
    case playPause
    case backward
    case forward
    case tracks
    case subtitle(String)
    case audio(String)
}

/// The controls overlay: title, play/pause, ±10 s, a scrubber with a thumbnail preview bubble and
/// chapter tick marks, a skip intro button, a subtitles and audio panel and an auto-hide timer.
///
/// Put it over any video surface, or use `PlayerView`, which does that for you.
///
/// - **tvOS**: the scrubber is focusable. Left and right on the D-pad or the edges of the Siri
///   Remote's clickpad scrub (quick repeats accelerate), select or play/pause commits, Menu
///   cancels the scrub, closes the panel or hides the controls.
/// - **iOS**: tap to show or hide the controls, drag the scrubber to scrub (move your finger up or
///   down away from the bar to scrub more finely).
public struct PlayerControlsView: View {
    private let model: PlayerModel
    private let onDismiss: (() -> Void)?
    private let metrics = ControlMetrics.current

    @FocusState private var focus: ControlFocus?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #if os(iOS)
    @State private var dragStart: TimeInterval?
    #endif

    /// - Parameters:
    ///   - model: The player state.
    ///   - onDismiss: Shows a close button (iOS) and runs for the Menu button when there is
    ///     nothing left to close (tvOS). `nil` hides the close button and lets Menu go to the system.
    public init(model: PlayerModel, onDismiss: (() -> Void)? = nil) {
        self.model = model
        self.onDismiss = onDismiss
    }

    public var body: some View {
        ZStack {
            if model.controlsVisible || model.isTrackPanelPresented {
                scrim
                    .transition(.opacity)
            }

            #if os(iOS)
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    model.toggleControls()
                }
                .accessibilityHidden(true)
            #else
            if showsWakeArea {
                wakeArea
            }
            #endif

            if model.controlsVisible {
                controls
                    .disabled(model.isTrackPanelPresented)
                    .transition(.opacity)
            } else if let window = model.visibleSkipWindow, !model.isTrackPanelPresented {
                VStack {
                    Spacer(minLength: 0)
                    HStack {
                        Spacer(minLength: 0)
                        skipButton(window, revealsControlsOnMove: true)
                    }
                }
                .padding(.horizontal, metrics.edgePadding)
                .padding(.bottom, metrics.bottomPadding * 2)
                #if os(tvOS)
                .ignoresSafeArea()
                #endif
                .transition(.opacity)
            }

            if model.isBuffering && !model.isScrubbing {
                ProgressView()
                    #if os(iOS)
                    .controlSize(.large)
                    #endif
                    .tint(Color.white)
                    .allowsHitTesting(false)
            }

            if model.isTrackPanelPresented {
                trackPanel
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .foregroundStyle(Color.white)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: model.controlsVisible)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: model.isTrackPanelPresented)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: model.visibleSkipWindow)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: model.isScrubbing)
        #if os(tvOS)
        .defaultFocus($focus, preferredFocus)
        .onPlayPauseCommand {
            handlePlayPause()
        }
        .onExitCommand(perform: exitAction)
        .onAppear {
            focus = preferredFocus
        }
        .onChange(of: model.controlsVisible) {
            moveFocusToPreferred()
        }
        .onChange(of: model.isTrackPanelPresented) {
            moveFocusToPreferred()
        }
        #endif
    }

    // MARK: Layers

    private var scrim: some View {
        ZStack {
            LinearGradient(
                colors: [Color.black.opacity(0.65), Color.black.opacity(0)],
                startPoint: .top,
                endPoint: UnitPoint(x: 0.5, y: 0.32)
            )
            LinearGradient(
                colors: [Color.black.opacity(0), Color.black.opacity(0.8)],
                startPoint: UnitPoint(x: 0.5, y: 0.5),
                endPoint: .bottom
            )
            if model.isTrackPanelPresented {
                Color.black.opacity(0.35)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var controls: some View {
        #if os(tvOS)
        televisionControls
        #else
        phoneControls
        #endif
    }

    // MARK: tvOS

    #if os(tvOS)
    private var televisionControls: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: metrics.spacing) {
                chapterLabel
                    .opacity(model.isScrubbing ? 0 : 1)
                Spacer(minLength: 0)
                if let window = model.visibleSkipWindow {
                    skipButton(window, revealsControlsOnMove: false)
                }
            }
            .frame(minHeight: 90)
            .padding(.bottom, metrics.spacing)
            scrubber
            timeLabels
                .padding(.top, metrics.spacing * 0.7)
            HStack(spacing: metrics.spacing * 1.2) {
                transportButtons
                Spacer(minLength: 0)
                if model.showsTrackButton {
                    tracksButton
                }
            }
            .padding(.top, metrics.spacing * 1.4)
        }
        .padding(.horizontal, metrics.edgePadding)
        .padding(.top, metrics.edgePadding * 0.6)
        .padding(.bottom, metrics.bottomPadding)
        // The paddings already keep everything inside the TV-safe area; adding the system's
        // overscan insets on top would push the controls too far in.
        .ignoresSafeArea()
    }

    private var showsWakeArea: Bool {
        !model.controlsVisible && !model.isTrackPanelPresented && model.visibleSkipWindow == nil
    }

    /// While the controls are hidden this invisible button holds focus, so any click or swipe
    /// brings them back.
    private var wakeArea: some View {
        Button {
            model.showControls()
        } label: {
            Color.black.opacity(0.001)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(BareButtonStyle())
        .focused($focus, equals: .wake)
        .onMoveCommand { _ in
            model.showControls()
        }
        .accessibilityLabel("Show controls")
        .ignoresSafeArea()
    }

    private var preferredFocus: ControlFocus {
        if model.isTrackPanelPresented {
            return .subtitle(model.tracks.selectedSubtitleID ?? Self.subtitlesOffID)
        }
        if model.controlsVisible {
            return .scrubber
        }
        if model.visibleSkipWindow != nil {
            return .skip
        }
        return .wake
    }

    private func moveFocusToPreferred() {
        // The target may only appear in this update; assign once it is in the hierarchy.
        Task { @MainActor in
            focus = preferredFocus
        }
    }

    private func handleMove(_ direction: MoveCommandDirection) {
        switch direction {
        case .left:
            model.step(.backward)
        case .right:
            model.step(.forward)
        default:
            break
        }
    }

    private func handlePlayPause() {
        if model.isScrubbing {
            model.commitScrub()
            if !model.isPlaying {
                model.play()
            }
        } else {
            model.togglePlayPause()
            model.showControls()
        }
    }

    private var exitAction: (() -> Void)? {
        if model.isTrackPanelPresented {
            return { model.dismissTrackPanel() }
        }
        if model.isScrubbing {
            return { model.cancelScrub() }
        }
        if model.controlsVisible {
            return { model.hideControls() }
        }
        return onDismiss
    }
    #endif

    // MARK: iOS

    #if os(iOS)
    private var phoneControls: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 0) {
                header
                Spacer(minLength: 0)
                HStack(alignment: .bottom, spacing: metrics.spacing) {
                    chapterLabel
                        .opacity(model.isScrubbing ? 0 : 1)
                    Spacer(minLength: 0)
                    if let window = model.visibleSkipWindow {
                        skipButton(window, revealsControlsOnMove: false)
                    }
                }
                scrubber
                timeLabels
            }
            .padding(.horizontal, metrics.edgePadding)
            .padding(.top, metrics.edgePadding * 0.7)
            .padding(.bottom, metrics.bottomPadding)

            if !model.isScrubbing {
                HStack(spacing: metrics.playIconSize * 1.1) {
                    transportButtons
                }
                .transition(.opacity)
            }
        }
    }
    #endif

    // MARK: Shared pieces

    private var header: some View {
        HStack(alignment: .top, spacing: metrics.spacing) {
            VStack(alignment: .leading, spacing: metrics.spacing * 0.3) {
                Text(model.title)
                    .font(metrics.titleFont)
                    .lineLimit(1)
                if let subtitle = model.subtitle {
                    Text(subtitle)
                        .font(metrics.subtitleFont)
                        .foregroundStyle(Color.white.opacity(0.8))
                        .lineLimit(1)
                }
            }
            .shadow(color: Color.black.opacity(0.5), radius: 6)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            #if os(iOS)
            if model.showsTrackButton {
                tracksButton
            }
            if let onDismiss {
                Button(action: onDismiss) {
                    Label("Close", systemImage: "xmark")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 17, weight: .bold))
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(PlayerButtonStyle(kind: .circle))
            }
            #endif
        }
    }

    @ViewBuilder
    private var chapterLabel: some View {
        if let chapter = model.currentChapter {
            Text(chapter.title)
                .font(metrics.chapterFont)
                .foregroundStyle(Color.white.opacity(0.9))
                .lineLimit(1)
                .shadow(color: Color.black.opacity(0.5), radius: 4)
                .accessibilityLabel("Chapter: \(chapter.title)")
        }
    }

    private var timeLabels: some View {
        HStack {
            Text(model.elapsedText)
                .accessibilityLabel("Elapsed \(PlaybackTimeFormatter.accessibilityString(from: model.displayTime))")
            Spacer(minLength: 0)
            Text(model.remainingText)
                .accessibilityLabel("Remaining \(PlaybackTimeFormatter.accessibilityString(from: TimelineMath.remaining(time: model.displayTime, duration: model.duration)))")
        }
        .font(metrics.timeFont)
        .foregroundStyle(Color.white.opacity(0.85))
        .shadow(color: Color.black.opacity(0.5), radius: 3)
    }

    @ViewBuilder
    private var transportButtons: some View {
        let interval = model.configuration.skipInterval
        Button {
            model.skipBackward()
        } label: {
            Label("Back \(Int(interval)) seconds", systemImage: SkipSymbol.backward(for: interval))
                .labelStyle(.iconOnly)
                .font(.system(size: metrics.transportIconSize, weight: .semibold))
        }
        .buttonStyle(PlayerButtonStyle(kind: .circle))
        .focused($focus, equals: .backward)

        playPauseButton

        Button {
            model.skipForward()
        } label: {
            Label("Forward \(Int(interval)) seconds", systemImage: SkipSymbol.forward(for: interval))
                .labelStyle(.iconOnly)
                .font(.system(size: metrics.transportIconSize, weight: .semibold))
        }
        .buttonStyle(PlayerButtonStyle(kind: .circle))
        .focused($focus, equals: .forward)
    }

    private var playPauseButton: some View {
        Button {
            model.togglePlayPause()
        } label: {
            Label(model.isPlaying ? "Pause" : "Play", systemImage: model.isPlaying ? "pause.fill" : "play.fill")
                .labelStyle(.iconOnly)
                .font(.system(size: metrics.playIconSize, weight: .bold))
                .frame(width: metrics.playIconSize * 1.25, height: metrics.playIconSize * 1.25)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(PlayerButtonStyle(kind: .circle))
        .focused($focus, equals: .playPause)
    }

    private var tracksButton: some View {
        Button {
            model.presentTrackPanel()
        } label: {
            #if os(tvOS)
            Label("Subtitles & Audio", systemImage: "captions.bubble")
            #else
            Label("Subtitles & Audio", systemImage: "captions.bubble")
                .labelStyle(.iconOnly)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 22, height: 22)
            #endif
        }
        .buttonStyle(PlayerButtonStyle(kind: tracksButtonKind))
        .focused($focus, equals: .tracks)
        .accessibilityValue(model.tracks.subtitleSummary)
    }

    private var tracksButtonKind: PlayerButtonStyle.Kind {
        #if os(tvOS)
        return .capsule
        #else
        return .circle
        #endif
    }

    private func skipButton(_ window: SkipWindow, revealsControlsOnMove: Bool) -> some View {
        Button {
            model.skipVisibleWindow()
        } label: {
            Label(window.title, systemImage: "forward.end.fill")
                .labelStyle(.titleAndIcon)
        }
        .buttonStyle(PlayerButtonStyle(kind: .capsule))
        .focused($focus, equals: .skip)
        #if os(tvOS)
        .onMoveCommand(perform: revealsControlsOnMove ? { (_: MoveCommandDirection) in model.showControls() } : nil)
        #endif
        .transition(.opacity.combined(with: .scale(scale: 0.9)))
    }

    // MARK: Scrubber

    private var scrubber: some View {
        scrubberInput
            .overlay(alignment: .topLeading) {
                GeometryReader { proxy in
                    if let time = model.scrubTime {
                        ThumbnailBubble(
                            thumbnail: model.scrubThumbnail,
                            time: PlaybackTimeFormatter.string(from: time, reference: model.duration),
                            chapterTitle: model.currentChapter?.title,
                            metrics: metrics
                        )
                        .offset(
                            x: TimelineMath.bubbleOffset(
                                progress: model.progress,
                                width: proxy.size.width,
                                bubbleWidth: metrics.thumbnailSize.width
                            ),
                            y: -(metrics.bubbleHeight + metrics.bubbleGap)
                        )
                        .transition(.opacity)
                    }
                }
                .allowsHitTesting(false)
            }
            .accessibilityElement()
            .accessibilityLabel("Timeline")
            .accessibilityValue("\(model.elapsedText) of \(PlaybackTimeFormatter.string(from: model.duration))")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment:
                    model.seek(to: model.playbackTime + model.configuration.skipInterval)
                case .decrement:
                    model.seek(to: model.playbackTime - model.configuration.skipInterval)
                @unknown default:
                    break
                }
            }
    }

    private func timelineBar(emphasized: Bool) -> some View {
        TimelineBar(
            progress: model.progress,
            playbackProgress: model.isScrubbing ? model.playbackProgress : nil,
            buffered: model.bufferedSegments,
            chapterTicks: model.chapterTicks,
            isEmphasized: emphasized,
            metrics: metrics
        )
    }

    #if os(tvOS)
    private var scrubberInput: some View {
        Button {
            if model.isScrubbing {
                model.commitScrub()
            } else {
                model.togglePlayPause()
            }
        } label: {
            timelineBar(emphasized: focus == .scrubber || model.isScrubbing)
                .padding(.vertical, metrics.spacing * 0.6)
                .contentShape(Rectangle())
        }
        .buttonStyle(BareButtonStyle())
        .focused($focus, equals: .scrubber)
        .onMoveCommand { direction in
            handleMove(direction)
        }
    }
    #else
    private var scrubberInput: some View {
        timelineBar(emphasized: model.isScrubbing)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
            .overlay {
                GeometryReader { proxy in
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(dragGesture(width: proxy.size.width))
                }
            }
    }

    private func dragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let duration = model.duration
                guard duration > 0, width > 0 else { return }
                let start: TimeInterval
                if let dragStart {
                    start = dragStart
                } else {
                    // The scrub starts under the finger, then follows it relative to that point.
                    start = TimelineMath.time(atLocation: value.startLocation.x, width: width, duration: duration)
                    dragStart = start
                    model.beginScrubbing()
                }
                let target = TimelineMath.scrubTime(
                    from: start,
                    translation: value.translation.width,
                    verticalOffset: value.translation.height,
                    width: width,
                    duration: duration
                )
                let tolerance = TimelineMath.seconds(
                    forPoints: model.configuration.dragSnapDistance,
                    width: width,
                    duration: duration
                )
                model.scrub(to: target, snapTolerance: tolerance)
            }
            .onEnded { _ in
                dragStart = nil
                model.commitScrub()
            }
    }
    #endif

    // MARK: Track panel

    static let subtitlesOffID = "__off__"

    private var trackPanel: some View {
        HStack(spacing: 0) {
            #if os(iOS)
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    model.dismissTrackPanel()
                }
            #else
            Spacer(minLength: 0)
            #endif
            panelContent
                .frame(width: metrics.panelWidth)
                .frame(maxHeight: .infinity)
                .background {
                    Rectangle()
                        .fill(Color(white: 0.07).opacity(0.94))
                        .ignoresSafeArea()
                }
        }
    }

    private var panelContent: some View {
        VStack(alignment: .leading, spacing: metrics.spacing) {
            #if os(iOS)
            HStack {
                Text("Subtitles & Audio")
                    .font(.system(size: 15, weight: .bold))
                Spacer(minLength: 0)
                Button {
                    model.dismissTrackPanel()
                } label: {
                    Label("Done", systemImage: "xmark")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 14, weight: .bold))
                }
                .buttonStyle(PlayerButtonStyle(kind: .circle))
            }
            #endif
            HStack(alignment: .top, spacing: metrics.spacing) {
                trackColumn(
                    title: "Subtitles",
                    rows: subtitleRows,
                    focusValue: { ControlFocus.subtitle($0) },
                    select: { id in
                        model.selectSubtitle(id == Self.subtitlesOffID ? nil : id)
                    }
                )
                if !model.tracks.audio.isEmpty {
                    trackColumn(
                        title: "Audio",
                        rows: audioRows,
                        focusValue: { ControlFocus.audio($0) },
                        select: { id in
                            model.selectAudio(id)
                        }
                    )
                }
            }
        }
        .padding(.horizontal, metrics.spacing * 1.5)
        .padding(.vertical, metrics.edgePadding * 0.6)
        #if os(tvOS)
        .focusSection()
        #endif
    }

    private var subtitleRows: [TrackRow] {
        let tracks = model.tracks
        var rows = [TrackRow(id: Self.subtitlesOffID, title: "Off", isSelected: tracks.selectedSubtitleID == nil)]
        for track in tracks.subtitles {
            rows.append(TrackRow(id: track.id, title: track.fullName, isSelected: track.id == tracks.selectedSubtitleID))
        }
        return rows
    }

    private var audioRows: [TrackRow] {
        let tracks = model.tracks
        return tracks.audio.map { track in
            TrackRow(id: track.id, title: track.fullName, isSelected: track.id == tracks.selectedAudioID)
        }
    }

    private struct TrackRow: Identifiable {
        let id: String
        let title: String
        let isSelected: Bool
    }

    private func trackColumn(
        title: String,
        rows: [TrackRow],
        focusValue: @escaping (String) -> ControlFocus,
        select: @escaping (String) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: metrics.spacing * 0.5) {
            Text(title.uppercased())
                .font(metrics.panelHeaderFont)
                .tracking(1.5)
                .foregroundStyle(Color.white.opacity(0.6))
                .padding(.horizontal, metrics.spacing)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: metrics.spacing * 0.3) {
                    ForEach(rows) { row in
                        Button {
                            select(row.id)
                        } label: {
                            HStack(spacing: metrics.spacing * 0.6) {
                                Image(systemName: "checkmark")
                                    .font(metrics.panelRowFont.weight(.bold))
                                    .opacity(row.isSelected ? 1 : 0)
                                Text(row.title)
                                    .font(metrics.panelRowFont)
                                Spacer(minLength: 0)
                            }
                        }
                        .buttonStyle(PlayerButtonStyle(kind: .row))
                        .focused($focus, equals: focusValue(row.id))
                        .accessibilityAddTraits(row.isSelected ? .isSelected : [])
                    }
                }
                .padding(metrics.spacing * 0.7)
            }
            // tvOS scroll views draw outside their bounds; keep the rows inside the panel.
            .clipped()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
