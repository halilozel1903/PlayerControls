import CoreGraphics
import Foundation

/// Draws placeholder thumbnails with Core Graphics: a landscape whose sky moves from dusk
/// through night to dawn over the video's duration, so every scrub position looks different.
/// No video, no assets, no network: made for previews, screenshots and tests.
public struct PreviewThumbnailProvider: ThumbnailProvider {
    public var duration: TimeInterval
    public var timeline: ThumbnailTimeline
    /// The image size in pixels.
    public var pixelSize: CGSize

    public init(duration: TimeInterval, interval: TimeInterval = 10, pixelSize: CGSize = CGSize(width: 384, height: 216)) {
        self.duration = duration
        timeline = ThumbnailTimeline(interval: interval)
        self.pixelSize = pixelSize
    }

    public func thumbnail(at time: TimeInterval) async -> Thumbnail? {
        let key = timeline.key(for: time, duration: duration)
        let progress = TimelineMath.progress(of: key, duration: duration)
        guard let image = Self.renderLandscape(progress: progress, size: pixelSize) else { return nil }
        return Thumbnail(image: image, time: key)
    }

    /// Renders the placeholder landscape for a point in the video, from `0` to `1`.
    public static func renderLandscape(progress: Double, size: CGSize) -> CGImage? {
        let width = max(1, Int(size.width))
        let height = max(1, Int(size.height))
        guard
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { return nil }

        let w = CGFloat(width)
        let h = CGFloat(height)
        let palette = Palette(progress: progress)

        // Core Graphics has its origin at the bottom left: y grows upward.
        if let sky = CGGradient(
            colorsSpace: space,
            colors: [palette.horizon, palette.zenith] as CFArray,
            locations: [0, 1]
        ) {
            context.drawLinearGradient(sky, start: CGPoint(x: 0, y: h * 0.35), end: CGPoint(x: 0, y: h), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }

        // The sun or moon travels across the sky.
        let orbX = w * CGFloat(0.12 + 0.76 * progress)
        let orbY = h * CGFloat(0.45 + 0.35 * sin(progress * .pi))
        let orbRadius = h * 0.09
        if let glow = CGGradient(
            colorsSpace: space,
            colors: [palette.orb.copy(alpha: 0.55) ?? palette.orb, palette.orb.copy(alpha: 0) ?? palette.orb] as CFArray,
            locations: [0, 1]
        ) {
            context.drawRadialGradient(glow, startCenter: CGPoint(x: orbX, y: orbY), startRadius: orbRadius, endCenter: CGPoint(x: orbX, y: orbY), endRadius: orbRadius * 4, options: [])
        }
        context.setFillColor(palette.orb)
        context.fillEllipse(in: CGRect(x: orbX - orbRadius, y: orbY - orbRadius, width: orbRadius * 2, height: orbRadius * 2))

        // Three mountain ranges, lighter in the distance.
        let ranges: [(color: CGColor, base: CGFloat, peaks: [CGFloat])] = [
            (palette.far, 0.38, [0.30, 0.52, 0.41, 0.60, 0.44, 0.55, 0.36]),
            (palette.middle, 0.26, [0.36, 0.28, 0.47, 0.33, 0.42, 0.25]),
            (palette.near, 0.0, [0.20, 0.27, 0.14, 0.24, 0.12]),
        ]
        for range in ranges {
            context.setFillColor(range.color)
            context.beginPath()
            context.move(to: CGPoint(x: 0, y: 0))
            let step = w / CGFloat(range.peaks.count - 1)
            for (index, peak) in range.peaks.enumerated() {
                context.addLine(to: CGPoint(x: CGFloat(index) * step, y: h * peak))
            }
            context.addLine(to: CGPoint(x: w, y: 0))
            context.closePath()
            context.fillPath()
        }
        return context.makeImage()
    }

    private struct Palette {
        let zenith: CGColor
        let horizon: CGColor
        let orb: CGColor
        let far: CGColor
        let middle: CGColor
        let near: CGColor

        init(progress: Double) {
            // Dusk, night, deep night, dawn: interpolated along the video.
            let keys: [[Double]] = [
                // zenith rgb, horizon rgb, orb rgb
                [0.16, 0.20, 0.42, 0.98, 0.55, 0.36, 1.00, 0.86, 0.62],
                [0.04, 0.10, 0.24, 0.20, 0.42, 0.52, 0.86, 0.92, 1.00],
                [0.02, 0.04, 0.12, 0.10, 0.36, 0.40, 0.80, 0.86, 0.96],
                [0.22, 0.30, 0.56, 1.00, 0.70, 0.50, 1.00, 0.93, 0.74],
            ]
            let position = min(max(progress, 0), 1) * Double(keys.count - 1)
            let lower = min(Int(position), keys.count - 2)
            let fraction = position - Double(lower)
            let mixed = zip(keys[lower], keys[lower + 1]).map { $0 + ($1 - $0) * fraction }
            func color(_ offset: Int, alpha: Double = 1) -> CGColor {
                CGColor(srgbRed: mixed[offset], green: mixed[offset + 1], blue: mixed[offset + 2], alpha: alpha)
            }
            zenith = color(0)
            horizon = color(3)
            orb = color(6)
            let shade = 0.55 + 0.25 * (1 - abs(0.5 - progress))
            far = CGColor(srgbRed: mixed[3] * 0.45 * shade, green: mixed[4] * 0.5 * shade, blue: mixed[5] * 0.62 * shade, alpha: 1)
            middle = CGColor(srgbRed: mixed[0] * 0.8, green: mixed[1] * 0.85, blue: mixed[2] * 0.9, alpha: 1)
            near = CGColor(srgbRed: 0.02, green: 0.03, blue: 0.05, alpha: 1)
        }
    }
}
