import SwiftUI

/// Sizes of the controls: large and spread out for the ten-foot Apple TV screen, compact for an
/// iPhone, where the player may be only a couple of hundred points tall.
struct ControlMetrics {
    var edgePadding: CGFloat
    var bottomPadding: CGFloat
    var titleFont: Font
    var subtitleFont: Font
    var chapterFont: Font
    var timeFont: Font
    var barHeight: CGFloat
    var emphasizedBarHeight: CGFloat
    var tickWidth: CGFloat
    var knobSize: CGFloat
    var thumbnailSize: CGSize
    var bubbleLabelHeight: CGFloat
    var bubbleGap: CGFloat
    var transportIconSize: CGFloat
    var playIconSize: CGFloat
    var buttonFont: Font
    var spacing: CGFloat
    var panelWidth: CGFloat
    var panelRowFont: Font
    var panelHeaderFont: Font

    /// The bubble's full height: the thumbnail and the time label under it.
    var bubbleHeight: CGFloat { thumbnailSize.height + bubbleLabelHeight }

    static var current: ControlMetrics {
        #if os(tvOS)
        return .television
        #else
        return .phone
        #endif
    }

    static var television: ControlMetrics {
        ControlMetrics(
            edgePadding: 90,
            bottomPadding: 60,
            titleFont: .system(size: 50, weight: .heavy),
            subtitleFont: .system(size: 30, weight: .semibold),
            chapterFont: .system(size: 28, weight: .semibold),
            timeFont: .system(size: 26, weight: .semibold).monospacedDigit(),
            barHeight: 10,
            emphasizedBarHeight: 16,
            tickWidth: 5,
            knobSize: 0,
            thumbnailSize: CGSize(width: 400, height: 225),
            bubbleLabelHeight: 48,
            bubbleGap: 22,
            transportIconSize: 30,
            playIconSize: 30,
            buttonFont: .system(size: 26, weight: .semibold),
            spacing: 22,
            panelWidth: 820,
            panelRowFont: .system(size: 30, weight: .medium),
            panelHeaderFont: .system(size: 26, weight: .bold)
        )
    }

    static var phone: ControlMetrics {
        ControlMetrics(
            edgePadding: 14,
            bottomPadding: 10,
            titleFont: .system(size: 16, weight: .bold),
            subtitleFont: .system(size: 12, weight: .medium),
            chapterFont: .system(size: 12, weight: .semibold),
            timeFont: .system(size: 12, weight: .semibold).monospacedDigit(),
            barHeight: 4,
            emphasizedBarHeight: 8,
            tickWidth: 2,
            knobSize: 13,
            thumbnailSize: CGSize(width: 144, height: 81),
            bubbleLabelHeight: 22,
            bubbleGap: 10,
            transportIconSize: 26,
            playIconSize: 38,
            buttonFont: .system(size: 15, weight: .semibold),
            spacing: 8,
            panelWidth: 340,
            panelRowFont: .system(size: 15, weight: .medium),
            panelHeaderFont: .system(size: 12, weight: .bold)
        )
    }
}
