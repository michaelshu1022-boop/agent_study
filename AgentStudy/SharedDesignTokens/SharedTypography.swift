import SwiftUI

/// Dynamic Type semantic typography helpers honoring New York serif headings,
/// SF Pro body copy, and SF Mono protocol tokens with zero fixed-point sizes.
public enum SharedTypography: Sendable {
    public static let displayTitle = Font.system(.largeTitle, design: .serif).bold()
    public static let sectionTitle = Font.system(.title2, design: .serif).bold()
    public static let cardTitle = Font.system(.headline, design: .default)
    public static let body = Font.system(.body, design: .default)
    public static let subheadline = Font.system(.subheadline, design: .default)
    public static let footnote = Font.system(.footnote, design: .default)
    public static let protocolCode = Font.system(.callout, design: .monospaced)
    public static let codeBlock = Font.system(.footnote, design: .monospaced)
    public static let protocolBadge = Font.system(.footnote, design: .monospaced).weight(.semibold)
}
