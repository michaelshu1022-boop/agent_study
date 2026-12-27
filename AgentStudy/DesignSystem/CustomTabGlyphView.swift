import SwiftUI

/// Bespoke multi-layered SwiftUI vector glyphs for the 4 primary navigation tabs
/// (`课程`, `练习`, `笔记`, `我的`), shared between the custom compact bottom bar
/// and the iPad sidebar with zero system symbol dependencies.
public struct CustomTabGlyphView: View {
    @Environment(\.colorScheme) private var colorScheme

    private let tab: PrimaryTab
    private let isSelected: Bool
    private let accent: Color
    private let size: CGFloat

    public init(
        tab: PrimaryTab,
        isSelected: Bool,
        accent: Color = SharedDesignTokens.accentTerracotta,
        size: CGFloat = 24
    ) {
        self.tab = tab
        self.isSelected = isSelected
        self.accent = accent
        self.size = size
    }

    public var body: some View {
        ZStack {
            switch tab {
            case .pathMap: pathMapGlyph
            case .practiceLab: practiceLabGlyph
            case .craftVault: craftVaultGlyph
            case .profile: profileGlyph
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    // MARK: - Shared Palette Tokens

    private var primaryTint: Color { isSelected ? accent : SharedDesignTokens.inkSecondary }

    private var primaryGradient: LinearGradient {
        let top = isSelected ? 1.0 : (colorScheme == .dark ? 0.92 : 0.84)
        let bottom = isSelected ? 0.84 : (colorScheme == .dark ? 0.72 : 0.68)
        return LinearGradient(colors: [primaryTint.opacity(top), primaryTint.opacity(bottom)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var sparkGradient: LinearGradient {
        guard isSelected else { return primaryGradient }
        return LinearGradient(colors: [SharedDesignTokens.statusWarning, accent], startPoint: .top, endPoint: .bottom)
    }

    private var specularColor: Color { Color.white.opacity(isSelected ? (colorScheme == .dark ? 0.90 : 0.94) : 0.52) }

    // MARK: - 1. Path Map (`课程`): S-Curve Stepping Path & 3 Tactile Nodes

    private var pathMapGlyph: some View {
        let steps = [CGPoint(x: 0.24, y: 0.80), CGPoint(x: 0.50, y: 0.51)]
        let goal = [CGPoint(x: 0.76, y: 0.22)]
        return ZStack {
            WindingPathCurveShape()
                .stroke(primaryTint.opacity(isSelected ? 0.24 : 0.13), style: StrokeStyle(lineWidth: size * 0.21, lineCap: .round, lineJoin: .round))
            WindingPathCurveShape()
                .stroke(primaryGradient, style: StrokeStyle(lineWidth: size * 0.105, lineCap: .round, lineJoin: .round))
            if isSelected {
                PathNodesShape(centers: goal, radiusFraction: 0.195).fill(accent.opacity(colorScheme == .dark ? 0.30 : 0.22))
            }
            PathNodesShape(centers: steps, radiusFraction: 0.125).fill(primaryGradient)
            PathNodesShape(centers: steps, radiusFraction: 0.046).fill(specularColor.opacity(0.80))
            PathNodesShape(centers: goal, radiusFraction: 0.145).fill(primaryGradient)
            PathNodesShape(centers: goal, radiusFraction: 0.062).fill(specularColor)
        }
    }

    // MARK: - 2. Practice Lab (`练习`): Sculpted Anvil & 4-Point Spark

    private var practiceLabGlyph: some View {
        ZStack {
            AnvilBodyShape().fill(primaryGradient)
            NormalizedRoundedRectShape(x: 0.25, y: 0.45, w: 0.58, h: 0.055, cornerFraction: 0.028)
                .fill(Color.white.opacity(isSelected ? 0.38 : 0.20))
            NormalizedRoundedRectShape(x: 0.26, y: 0.825, w: 0.52, h: 0.055, cornerFraction: 0.028)
                .fill(SharedDesignTokens.inkPrimary.opacity(isSelected ? 0.18 : 0.12))
            FourPointSparkShape(center: CGPoint(x: 0.68, y: 0.22), outerRadius: 0.16, innerRadius: 0.044)
                .fill(sparkGradient)
            FourPointSparkShape(center: CGPoint(x: 0.43, y: 0.26), outerRadius: 0.068, innerRadius: 0.022)
                .fill(isSelected ? SharedDesignTokens.statusWarning : primaryTint.opacity(0.75))
            if isSelected {
                PathNodesShape(centers: [CGPoint(x: 0.68, y: 0.22)], radiusFraction: 0.036)
                    .fill(Color.white.opacity(0.92))
            }
        }
    }

    // MARK: - 3. Craft Vault (`笔记`): Layered Notebook & Hanging Bookmark

    private var craftVaultGlyph: some View {
        ZStack {
            NormalizedRoundedRectShape(x: 0.24, y: 0.17, w: 0.60, h: 0.69, cornerFraction: 0.12)
                .fill(primaryTint.opacity(isSelected ? 0.28 : 0.20))
            BookmarkRibbonShape()
                .fill(isSelected ? accent : primaryTint.opacity(0.82))
            NormalizedRoundedRectShape(x: 0.17, y: 0.11, w: 0.61, h: 0.69, cornerFraction: 0.12)
                .fill(primaryGradient)
            NotebookSpineShape()
                .fill(SharedDesignTokens.inkPrimary.opacity(isSelected ? 0.20 : 0.14))
            NotebookRuledLinesShape()
                .stroke(specularColor, style: StrokeStyle(lineWidth: size * 0.075, lineCap: .round))
        }
    }

    // MARK: - 4. Profile (`我的`): Concentric Mastery Bullseye

    private var profileGlyph: some View {
        ZStack {
            Circle().fill(primaryTint.opacity(isSelected ? 0.15 : 0.09)).padding(size * 0.07)
            Circle().strokeBorder(primaryGradient, lineWidth: size * 0.10).padding(size * 0.07)
            Circle().fill(primaryTint.opacity(isSelected ? 0.20 : 0.11)).padding(size * 0.24)
            Circle().strokeBorder(primaryGradient, lineWidth: size * 0.09).padding(size * 0.24)
            Circle().fill(primaryGradient).frame(width: size * 0.24, height: size * 0.24)
            Circle()
                .fill(specularColor)
                .frame(width: size * 0.085, height: size * 0.085)
                .offset(x: -size * 0.03, y: -size * 0.03)
        }
    }
}

// MARK: - Bespoke Vector Geometry Shapes

private func normalizedPoint(_ rect: CGRect, _ x: CGFloat, _ y: CGFloat) -> CGPoint {
    CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
}

private struct NormalizedRoundedRectShape: Shape {
    let x, y, w, h, cornerFraction: CGFloat
    func path(in rect: CGRect) -> Path {
        let frame = CGRect(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y, width: rect.width * w, height: rect.height * h)
        return Path(roundedRect: frame, cornerRadius: min(rect.width, rect.height) * cornerFraction)
    }
}

private struct WindingPathCurveShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: normalizedPoint(rect, 0.24, 0.80))
        path.addCurve(to: normalizedPoint(rect, 0.50, 0.51), control1: normalizedPoint(rect, 0.88, 0.84), control2: normalizedPoint(rect, 0.84, 0.54))
        path.addCurve(to: normalizedPoint(rect, 0.76, 0.22), control1: normalizedPoint(rect, 0.16, 0.48), control2: normalizedPoint(rect, 0.12, 0.18))
        return path
    }
}

private struct PathNodesShape: Shape {
    let centers: [CGPoint]
    let radiusFraction: CGFloat
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let r = min(rect.width, rect.height) * radiusFraction
        for c in centers {
            let p = normalizedPoint(rect, c.x, c.y)
            path.addEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
        }
        return path
    }
}

private struct AnvilBodyShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: normalizedPoint(rect, 0.08, 0.50))
        path.addQuadCurve(to: normalizedPoint(rect, 0.27, 0.43), control: normalizedPoint(rect, 0.15, 0.44))
        path.addLine(to: normalizedPoint(rect, 0.86, 0.43))
        path.addQuadCurve(to: normalizedPoint(rect, 0.88, 0.54), control: normalizedPoint(rect, 0.90, 0.48))
        path.addQuadCurve(to: normalizedPoint(rect, 0.69, 0.61), control: normalizedPoint(rect, 0.76, 0.55))
        path.addQuadCurve(to: normalizedPoint(rect, 0.81, 0.85), control: normalizedPoint(rect, 0.71, 0.75))
        path.addQuadCurve(to: normalizedPoint(rect, 0.77, 0.89), control: normalizedPoint(rect, 0.83, 0.89))
        path.addLine(to: normalizedPoint(rect, 0.27, 0.89))
        path.addQuadCurve(to: normalizedPoint(rect, 0.23, 0.85), control: normalizedPoint(rect, 0.21, 0.89))
        path.addQuadCurve(to: normalizedPoint(rect, 0.36, 0.61), control: normalizedPoint(rect, 0.34, 0.75))
        path.addQuadCurve(to: normalizedPoint(rect, 0.08, 0.50), control: normalizedPoint(rect, 0.21, 0.59))
        path.closeSubpath()
        return path
    }
}

private struct FourPointSparkShape: Shape {
    let center: CGPoint
    let outerRadius, innerRadius: CGFloat
    func path(in rect: CGRect) -> Path {
        let p = normalizedPoint(rect, center.x, center.y)
        let u = min(rect.width, rect.height)
        let (o, i) = (u * outerRadius, u * innerRadius)
        var path = Path()
        path.move(to: CGPoint(x: p.x, y: p.y - o))
        path.addQuadCurve(to: CGPoint(x: p.x + o, y: p.y), control: CGPoint(x: p.x + i, y: p.y - i))
        path.addQuadCurve(to: CGPoint(x: p.x, y: p.y + o), control: CGPoint(x: p.x + i, y: p.y + i))
        path.addQuadCurve(to: CGPoint(x: p.x - o, y: p.y), control: CGPoint(x: p.x - i, y: p.y + i))
        path.addQuadCurve(to: CGPoint(x: p.x, y: p.y - o), control: CGPoint(x: p.x - i, y: p.y - i))
        path.closeSubpath()
        return path
    }
}

private struct NotebookSpineShape: Shape {
    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) * 0.12
        let (minX, maxX) = (rect.minX + rect.width * 0.17, rect.minX + rect.width * 0.32)
        let (minY, maxY) = (rect.minY + rect.height * 0.11, rect.minY + rect.height * 0.80)
        var path = Path()
        path.move(to: CGPoint(x: maxX, y: minY))
        path.addLine(to: CGPoint(x: minX + r, y: minY))
        path.addQuadCurve(to: CGPoint(x: minX, y: minY + r), control: CGPoint(x: minX, y: minY))
        path.addLine(to: CGPoint(x: minX, y: maxY - r))
        path.addQuadCurve(to: CGPoint(x: minX + r, y: maxY), control: CGPoint(x: minX, y: maxY))
        path.addLine(to: CGPoint(x: maxX, y: maxY))
        path.closeSubpath()
        return path
    }
}

private struct NotebookRuledLinesShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: normalizedPoint(rect, 0.41, 0.34))
        path.addLine(to: normalizedPoint(rect, 0.68, 0.34))
        path.move(to: normalizedPoint(rect, 0.41, 0.50))
        path.addLine(to: normalizedPoint(rect, 0.62, 0.50))
        return path
    }
}

private struct BookmarkRibbonShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: normalizedPoint(rect, 0.55, 0.70))
        path.addLine(to: normalizedPoint(rect, 0.71, 0.70))
        path.addLine(to: normalizedPoint(rect, 0.71, 0.94))
        path.addLine(to: normalizedPoint(rect, 0.63, 0.875))
        path.addLine(to: normalizedPoint(rect, 0.55, 0.94))
        path.closeSubpath()
        return path
    }
}
