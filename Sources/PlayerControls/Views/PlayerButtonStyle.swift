import SwiftUI

/// Buttons of the controls overlay.
///
/// On tvOS a custom button style replaces the system focus effect, so this style draws its own:
/// the focused button turns white with dark content and grows a little. On iOS the buttons are
/// white glyphs with a soft shadow that dim while pressed.
struct PlayerButtonStyle: ButtonStyle {
    enum Kind {
        /// A round icon button, such as play/pause.
        case circle
        /// A pill with an icon and text, such as "Skip Intro".
        case capsule
        /// A full-width row in the track panel.
        case row
    }

    var kind: Kind
    var metrics: ControlMetrics = .current

    func makeBody(configuration: Configuration) -> some View {
        PlayerButtonBody(configuration: configuration, kind: kind, metrics: metrics)
    }
}

private struct PlayerButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let kind: PlayerButtonStyle.Kind
    let metrics: ControlMetrics

    @Environment(\.isFocused) private var isFocused
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .font(metrics.buttonFont)
            .lineLimit(1)
            .foregroundStyle(foreground)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: kind == .row ? .infinity : nil, alignment: .leading)
            .background { background }
            .contentShape(shape)
            .scaleEffect(scale)
            .shadow(color: Color.black.opacity(isFocused ? 0.45 : 0), radius: metrics.spacing, x: 0, y: metrics.spacing * 0.45)
            .opacity(isEnabled ? (configuration.isPressed && !isTelevision ? 0.6 : 1) : 0.45)
            .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.78), value: isFocused)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }

    private var isTelevision: Bool {
        #if os(tvOS)
        return true
        #else
        return false
        #endif
    }

    private var shape: AnyShape {
        switch kind {
        case .circle: return AnyShape(Circle())
        case .capsule: return AnyShape(Capsule())
        case .row: return AnyShape(RoundedRectangle(cornerRadius: metrics.spacing * 0.6, style: .continuous))
        }
    }

    private var foreground: Color {
        isTelevision && isFocused ? Color.black : Color.white
    }

    @ViewBuilder
    private var background: some View {
        if isTelevision {
            shape.fill(isFocused ? Color.white : (kind == .row ? Color.clear : Color.white.opacity(0.16)))
        } else {
            switch kind {
            case .circle:
                Color.clear
            case .capsule:
                shape
                    .fill(Color.black.opacity(0.55))
                    .overlay { shape.stroke(Color.white.opacity(0.55), lineWidth: 1) }
            case .row:
                shape.fill(configuration.isPressed ? Color.white.opacity(0.15) : Color.clear)
            }
        }
    }

    private var horizontalPadding: CGFloat {
        switch kind {
        case .circle: return metrics.spacing * 0.9
        case .capsule: return metrics.spacing * 1.4
        case .row: return metrics.spacing
        }
    }

    private var verticalPadding: CGFloat {
        switch kind {
        case .circle: return metrics.spacing * 0.9
        case .capsule: return metrics.spacing * 0.75
        case .row: return metrics.spacing * 0.7
        }
    }

    private var scale: CGFloat {
        guard isTelevision else { return 1 }
        let base: CGFloat = isFocused ? (kind == .row ? 1.03 : 1.1) : 1
        return configuration.isPressed ? base * 0.95 : base
    }
}

/// A button style that draws only the label, for the scrubber and the invisible "wake" area
/// on tvOS, which draw their focus state themselves.
struct BareButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}
