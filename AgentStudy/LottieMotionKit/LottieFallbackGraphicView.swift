import SwiftUI

/// Pure-SwiftUI studio-grade static end-frame emblem paired with each `LottieMotionAsset`.
/// Rendered with zero idle CPU when Reduce Motion or Low Power Mode is active, or when a bundle asset is absent.
public struct LottieFallbackGraphicView: View {
    public let asset: LottieMotionAsset
    public let themeKey: String
    public let size: CGFloat

    @Environment(\.colorScheme) private var colorScheme

    public init(
        asset: LottieMotionAsset,
        themeKey: String,
        size: CGFloat = 64
    ) {
        self.asset = asset
        self.themeKey = themeKey
        self.size = size
    }

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: themeKey)
        ZStack {
            ambientStage(palette: palette)
            emblemArtwork(palette: palette)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(asset.displayTitle)
    }

    private var contrastMarkColor: Color {
        colorScheme == .dark
            ? SharedDesignTokens.canvasPrimary
            : SharedDesignTokens.surfaceCard
    }

    private var stageFillOpacity: Double {
        colorScheme == .dark ? 0.18 : 0.13
    }

    private var haloStrokeOpacity: Double {
        colorScheme == .dark ? 0.34 : 0.24
    }

    @ViewBuilder
    private func ambientStage(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        Circle()
            .fill(palette.accent.opacity(stageFillOpacity))
            .frame(width: size * 0.84, height: size * 0.84)

        Circle()
            .stroke(palette.accent.opacity(haloStrokeOpacity), lineWidth: max(1.2, size * 0.025))
            .frame(width: size * 0.88, height: size * 0.88)
    }

    @ViewBuilder
    private func emblemArtwork(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        switch asset {
        case .masteryStamp:
            masteryStampArtwork(palette: palette)
        case .streakFlame:
            streakFlameArtwork(palette: palette)
        case .shieldCrystallize:
            shieldCrystallizeArtwork(palette: palette)
        case .packetFlow:
            packetFlowArtwork(palette: palette)
        case .clinicDiagnosis:
            clinicDiagnosisArtwork(palette: palette)
        }
    }

    @ViewBuilder
    private func masteryStampArtwork(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        SealOctagonShape()
            .fill(palette.accent)
            .frame(width: size * 0.64, height: size * 0.64)

        Circle()
            .stroke(contrastMarkColor.opacity(0.36), lineWidth: max(1.0, size * 0.022))
            .frame(width: size * 0.48, height: size * 0.48)

        CheckmarkStrokeShape()
            .stroke(
                contrastMarkColor,
                style: StrokeStyle(lineWidth: max(2.2, size * 0.068), lineCap: .round, lineJoin: .round)
            )
            .frame(width: size * 0.34, height: size * 0.28)
    }

    @ViewBuilder
    private func streakFlameArtwork(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        FlameSilhouetteShape()
            .fill(palette.accent)
            .frame(width: size * 0.46, height: size * 0.58)
            .offset(y: size * 0.03)

        FlameInnerCoreShape()
            .fill(contrastMarkColor.opacity(0.88))
            .frame(width: size * 0.20, height: size * 0.28)
            .offset(y: size * 0.11)

        Circle()
            .fill(palette.accent.opacity(0.82))
            .frame(width: size * 0.085, height: size * 0.085)
            .offset(x: size * 0.16, y: -size * 0.22)

        Circle()
            .fill(palette.accent.opacity(0.68))
            .frame(width: size * 0.065, height: size * 0.065)
            .offset(x: -size * 0.18, y: -size * 0.15)
    }

    @ViewBuilder
    private func shieldCrystallizeArtwork(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        CrystalShieldShape()
            .fill(palette.accent)
            .frame(width: size * 0.54, height: size * 0.62)

        CrystalShieldFacetShape()
            .fill(contrastMarkColor.opacity(0.24))
            .frame(width: size * 0.54, height: size * 0.62)

        CrystalDiamondShape()
            .fill(contrastMarkColor.opacity(0.92))
            .frame(width: size * 0.20, height: size * 0.24)
            .offset(y: -size * 0.02)
    }

    @ViewBuilder
    private func packetFlowArtwork(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        Capsule()
            .fill(palette.accent.opacity(0.45))
            .frame(width: size * 0.52, height: max(2.2, size * 0.055))

        Circle()
            .fill(palette.accent)
            .frame(width: size * 0.16, height: size * 0.16)
            .offset(x: -size * 0.26)

        Circle()
            .fill(palette.accent)
            .frame(width: size * 0.16, height: size * 0.16)
            .offset(x: size * 0.26)

        Capsule()
            .fill(palette.accent)
            .frame(width: size * 0.22, height: size * 0.15)

        Circle()
            .fill(contrastMarkColor.opacity(0.92))
            .frame(width: size * 0.075, height: size * 0.075)
    }

    @ViewBuilder
    private func clinicDiagnosisArtwork(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        Circle()
            .trim(from: 0.08, to: 0.84)
            .stroke(
                palette.accent,
                style: StrokeStyle(lineWidth: max(2.4, size * 0.055), lineCap: .round)
            )
            .rotationEffect(.degrees(-90))
            .frame(width: size * 0.62, height: size * 0.62)

        Circle()
            .fill(palette.accent.opacity(0.18))
            .frame(width: size * 0.44, height: size * 0.44)

        CheckmarkStrokeShape()
            .stroke(
                palette.accent,
                style: StrokeStyle(lineWidth: max(2.4, size * 0.068), lineCap: .round, lineJoin: .round)
            )
            .frame(width: size * 0.30, height: size * 0.24)
    }

    // MARK: - Studio Vector Shapes

    private struct SealOctagonShape: Shape {
        func path(in rect: CGRect) -> Path {
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let radius = min(rect.width, rect.height) * 0.5
            let sides = 8
            var path = Path()
            for index in 0..<sides {
                let angle = (Double(index) * (360.0 / Double(sides)) - 22.5) * .pi / 180.0
                let point = CGPoint(
                    x: center.x + CGFloat(cos(angle)) * radius,
                    y: center.y + CGFloat(sin(angle)) * radius
                )
                if index == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
            path.closeSubpath()
            return path
        }
    }

    private struct CheckmarkStrokeShape: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX + rect.width * 0.08, y: rect.minY + rect.height * 0.54))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.38, y: rect.maxY - rect.height * 0.08))
            path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.06, y: rect.minY + rect.height * 0.10))
            return path
        }
    }

    private struct FlameSilhouetteShape: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addCurve(
                to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.62),
                control1: CGPoint(x: rect.midX + rect.width * 0.24, y: rect.minY + rect.height * 0.22),
                control2: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.38)
            )
            path.addCurve(
                to: CGPoint(x: rect.midX, y: rect.maxY),
                control1: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.86),
                control2: CGPoint(x: rect.midX + rect.width * 0.28, y: rect.maxY)
            )
            path.addCurve(
                to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.62),
                control1: CGPoint(x: rect.midX - rect.width * 0.28, y: rect.maxY),
                control2: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.86)
            )
            path.addCurve(
                to: CGPoint(x: rect.midX, y: rect.minY),
                control1: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.36),
                control2: CGPoint(x: rect.midX - rect.width * 0.24, y: rect.minY + rect.height * 0.22)
            )
            path.closeSubpath()
            return path
        }
    }

    private struct FlameInnerCoreShape: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addQuadCurve(
                to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.65),
                control: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.30)
            )
            path.addQuadCurve(
                to: CGPoint(x: rect.midX, y: rect.maxY),
                control: CGPoint(x: rect.maxX, y: rect.maxY)
            )
            path.addQuadCurve(
                to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.65),
                control: CGPoint(x: rect.minX, y: rect.maxY)
            )
            path.addQuadCurve(
                to: CGPoint(x: rect.midX, y: rect.minY),
                control: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.30)
            )
            path.closeSubpath()
            return path
        }
    }

    private struct CrystalShieldShape: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.20))
            path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.06, y: rect.minY + rect.height * 0.62))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.06, y: rect.minY + rect.height * 0.62))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.20))
            path.closeSubpath()
            return path
        }
    }

    private struct CrystalShieldFacetShape: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.20))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.06, y: rect.minY + rect.height * 0.62))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.closeSubpath()
            return path
        }
    }

    private struct CrystalDiamondShape: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
            path.closeSubpath()
            return path
        }
    }
}
