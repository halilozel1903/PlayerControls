import SwiftUI

/// The scrubber track: the whole timeline, the buffered ranges, the played part in the tint
/// color and gaps at chapter boundaries. Purely visual; input is handled by the views around it.
public struct TimelineBar: View {
    public var progress: Double
    public var playbackProgress: Double?
    public var buffered: [ClosedRange<Double>]
    public var chapterTicks: [Double]
    public var isEmphasized: Bool
    var metrics: ControlMetrics

    /// - Parameters:
    ///   - progress: The position of the playhead, from `0` to `1`.
    ///   - playbackProgress: While scrubbing, the real playback position, drawn as a thin marker.
    ///   - buffered: Buffered ranges from `0` to `1`.
    ///   - chapterTicks: Chapter boundaries from `0` to `1`.
    ///   - isEmphasized: Draws a thicker bar, for a focused or dragged scrubber.
    public init(
        progress: Double,
        playbackProgress: Double? = nil,
        buffered: [ClosedRange<Double>] = [],
        chapterTicks: [Double] = [],
        isEmphasized: Bool = false
    ) {
        self.init(
            progress: progress,
            playbackProgress: playbackProgress,
            buffered: buffered,
            chapterTicks: chapterTicks,
            isEmphasized: isEmphasized,
            metrics: .current
        )
    }

    init(
        progress: Double,
        playbackProgress: Double?,
        buffered: [ClosedRange<Double>],
        chapterTicks: [Double],
        isEmphasized: Bool,
        metrics: ControlMetrics
    ) {
        self.progress = progress
        self.playbackProgress = playbackProgress
        self.buffered = buffered
        self.chapterTicks = chapterTicks
        self.isEmphasized = isEmphasized
        self.metrics = metrics
    }

    public var body: some View {
        let height = isEmphasized ? metrics.emphasizedBarHeight : metrics.barHeight
        let knob = isEmphasized ? metrics.knobSize * 1.35 : metrics.knobSize
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.22))
                    ForEach(Array(buffered.enumerated()), id: \.offset) { _, range in
                        Capsule()
                            .fill(Color.white.opacity(0.32))
                            .frame(width: max(0, width * (range.upperBound - range.lowerBound)))
                            .offset(x: width * range.lowerBound)
                    }
                    Capsule()
                        .fill(.tint)
                        .frame(width: max(height, width * clamped(progress)))
                    if let playbackProgress {
                        Rectangle()
                            .fill(Color.white.opacity(0.9))
                            .frame(width: max(2, metrics.tickWidth))
                            .offset(x: width * clamped(playbackProgress) - max(2, metrics.tickWidth) / 2)
                    }
                }
                .frame(height: height)
                // Chapter boundaries are cut out of the bar, like the system player.
                .mask {
                    ZStack(alignment: .leading) {
                        Rectangle()
                        ForEach(Array(chapterTicks.enumerated()), id: \.offset) { _, tick in
                            Rectangle()
                                .frame(width: metrics.tickWidth)
                                .offset(x: width * clamped(tick) - metrics.tickWidth / 2)
                                .blendMode(.destinationOut)
                        }
                    }
                    .compositingGroup()
                }

                if knob > 0 {
                    Circle()
                        .fill(Color.white)
                        .frame(width: knob, height: knob)
                        .shadow(color: Color.black.opacity(0.35), radius: 3, x: 0, y: 1)
                        .offset(x: width * clamped(progress) - knob / 2)
                }
            }
            .frame(width: width, height: proxy.size.height, alignment: .leading)
        }
        .frame(height: max(height, knob))
        .animation(.easeOut(duration: 0.18), value: isEmphasized)
        .accessibilityHidden(true)
    }

    private func clamped(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }
}

/// The preview bubble above the scrubber: a thumbnail (or a dark frame while it loads), the
/// chapter title over its bottom edge, and the scrub time under it.
struct ThumbnailBubble: View {
    let thumbnail: Thumbnail?
    let time: String
    let chapterTitle: String?
    let metrics: ControlMetrics

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: metrics.thumbnailSize.height * 0.07, style: .continuous)
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Rectangle()
                    .fill(Color(white: 0.08))
                if let thumbnail {
                    Image(decorative: thumbnail.image, scale: 1)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: metrics.thumbnailSize.width, height: metrics.thumbnailSize.height)
                        .clipped()
                        .transition(.opacity)
                }
                if let chapterTitle {
                    Text(chapterTitle)
                        .font(metrics.chapterFont)
                        .lineLimit(1)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, metrics.spacing * 0.6)
                        .padding(.vertical, metrics.spacing * 0.35)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background {
                            LinearGradient(colors: [Color.clear, Color.black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                        }
                }
            }
            .frame(width: metrics.thumbnailSize.width, height: metrics.thumbnailSize.height)
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(Color.white.opacity(0.85), lineWidth: max(1.5, metrics.tickWidth * 0.6))
            }
            .shadow(color: Color.black.opacity(0.5), radius: metrics.spacing, x: 0, y: metrics.spacing * 0.4)

            Text(time)
                .font(metrics.timeFont)
                .foregroundStyle(Color.white)
                .shadow(color: Color.black.opacity(0.6), radius: 4)
                .frame(height: metrics.bubbleLabelHeight)
        }
        .frame(width: metrics.thumbnailSize.width, height: metrics.bubbleHeight, alignment: .top)
        .animation(.easeOut(duration: 0.15), value: thumbnail)
        .accessibilityElement(children: .combine)
    }
}
