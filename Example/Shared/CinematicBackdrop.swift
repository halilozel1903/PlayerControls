import SwiftUI

/// A still "frame" of the fictional episode, drawn with SwiftUI shapes: an arctic night with an
/// aurora over snowy ridges and a radio mast with a red beacon. Stands in for video in the demo
/// and its screenshots; no artwork or footage is bundled.
struct CinematicBackdrop: View {
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.01, green: 0.02, blue: 0.07),
                        Color(red: 0.03, green: 0.08, blue: 0.18),
                        Color(red: 0.07, green: 0.23, blue: 0.30),
                        Color(red: 0.32, green: 0.36, blue: 0.40),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                StarField()
                    .opacity(0.85)

                // The aurora: soft, blurred bands.
                AuroraBand(baseline: 0.30, amplitude: 0.07, thickness: 0.16, phase: 0.2, waves: 1.4)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.25, green: 1.0, blue: 0.62).opacity(0.0), Color(red: 0.25, green: 1.0, blue: 0.62).opacity(0.75), Color(red: 0.38, green: 0.55, blue: 1.0).opacity(0.0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .blur(radius: size.height * 0.03)
                AuroraBand(baseline: 0.22, amplitude: 0.05, thickness: 0.10, phase: 1.3, waves: 2.1)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.72, green: 0.35, blue: 1.0).opacity(0.0), Color(red: 0.45, green: 0.95, blue: 0.85).opacity(0.55), Color.clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .blur(radius: size.height * 0.025)

                // Moon with a halo.
                Circle()
                    .fill(Color(red: 0.95, green: 0.97, blue: 1.0))
                    .frame(width: size.height * 0.07, height: size.height * 0.07)
                    .shadow(color: Color.white.opacity(0.6), radius: size.height * 0.05)
                    .position(x: size.width * 0.8, y: size.height * 0.18)

                Ridge(heights: [0.42, 0.55, 0.47, 0.62, 0.50, 0.58, 0.44, 0.52])
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.55, green: 0.66, blue: 0.74), Color(red: 0.16, green: 0.24, blue: 0.32)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                Ridge(heights: [0.30, 0.38, 0.33, 0.45, 0.36, 0.30, 0.41])
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.30, green: 0.40, blue: 0.48), Color(red: 0.07, green: 0.11, blue: 0.16)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                RadioMast()
                    .stroke(Color(red: 0.02, green: 0.03, blue: 0.05), lineWidth: max(1.5, size.height * 0.004))
                    .frame(width: size.height * 0.07, height: size.height * 0.26)
                    .position(x: size.width * 0.28, y: size.height * (1 - 0.30) - size.height * 0.13)
                Circle()
                    .fill(Color(red: 1.0, green: 0.2, blue: 0.2))
                    .frame(width: size.height * 0.012, height: size.height * 0.012)
                    .shadow(color: Color.red, radius: size.height * 0.012)
                    .position(x: size.width * 0.28, y: size.height * (1 - 0.30) - size.height * 0.26)

                Ridge(heights: [0.20, 0.16, 0.24, 0.14, 0.19, 0.12])
                    .fill(Color(red: 0.02, green: 0.03, blue: 0.05))
            }
            .frame(width: size.width, height: size.height)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// A mountain range: straight lines between evenly spaced peaks, heights measured from the bottom.
private struct Ridge: Shape {
    var heights: [CGFloat]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard heights.count > 1 else { return path }
        let step = rect.width / CGFloat(heights.count - 1)
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        for (index, height) in heights.enumerated() {
            path.addLine(to: CGPoint(x: rect.minX + CGFloat(index) * step, y: rect.maxY - rect.height * height))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// A wavy ribbon across the sky.
private struct AuroraBand: Shape {
    var baseline: CGFloat
    var amplitude: CGFloat
    var thickness: CGFloat
    var phase: CGFloat
    var waves: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let samples = 48
        func y(_ x: CGFloat, offset: CGFloat) -> CGFloat {
            let angle = (x / rect.width) * waves * 2 * .pi + phase
            return rect.height * (baseline + offset + amplitude * sin(angle))
        }
        path.move(to: CGPoint(x: rect.minX, y: y(0, offset: 0)))
        for sample in 1...samples {
            let x = rect.width * CGFloat(sample) / CGFloat(samples)
            path.addLine(to: CGPoint(x: x, y: y(x, offset: 0)))
        }
        for sample in stride(from: samples, through: 0, by: -1) {
            let x = rect.width * CGFloat(sample) / CGFloat(samples)
            path.addLine(to: CGPoint(x: x, y: y(x, offset: thickness)))
        }
        path.closeSubpath()
        return path
    }
}

/// A lattice radio mast.
private struct RadioMast: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let top = CGPoint(x: rect.midX, y: rect.minY)
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: top)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        let rungs = 7
        for rung in 1..<rungs {
            let t = CGFloat(rung) / CGFloat(rungs)
            let y = rect.minY + rect.height * t
            let half = rect.width / 2 * t
            path.move(to: CGPoint(x: rect.midX - half, y: y))
            path.addLine(to: CGPoint(x: rect.midX + half, y: y))
        }
        return path
    }
}

/// Stars at fixed pseudo-random positions, so every launch draws the same sky.
private struct StarField: View {
    var body: some View {
        Canvas { context, size in
            var seed: UInt64 = 0x5EED_1234
            func next() -> CGFloat {
                seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return CGFloat(seed >> 33) / CGFloat(UInt64(1) << 31)
            }
            for _ in 0..<160 {
                let x = next() * size.width
                let y = next() * size.height * 0.6
                let radius = 0.6 + next() * 1.6
                let brightness = 0.35 + next() * 0.65
                let rect = CGRect(x: x, y: y, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(brightness)))
            }
        }
    }
}
