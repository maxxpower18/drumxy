import SwiftUI

/// Official Material 3 Dark + Purple design tokens on a pure #000000 OLED base for DrumXY.
/// 100% solid, opaque, matte tonal surfaces (zero glassmorphism, zero frosted blur, zero glow).
public enum DrumXYTheme {
    // Official Material 3 Dark neutral surface hierarchy on #000000 canvas
    public static let background               = Color(red: 0.000, green: 0.000, blue: 0.000) // #000000 (OLED base)
    public static let surfaceBar               = Color(red: 0.078, green: 0.071, blue: 0.094) // #141218 (M3 Dark Surface / App bars)
    public static let surfaceContainerLow      = Color(red: 0.114, green: 0.106, blue: 0.125) // #1D1B20 (M3 Dark Surface Container / Dashboard cards)
    public static let surfaceContainer         = Color(red: 0.145, green: 0.137, blue: 0.165) // #25232A (M3 Dark Nested tile base)
    public static let surfaceContainerHigh     = Color(red: 0.169, green: 0.161, blue: 0.188) // #2B2930 (M3 Dark Surface Container High / Controls & Dial face)
    public static let surfaceContainerHighest  = Color(red: 0.212, green: 0.204, blue: 0.231) // #36343B (M3 Dark Surface Container Highest / Tracks)

    // Official Material 3 Dark Purple semantic role pairs
    public static let primary                  = Color(red: 0.816, green: 0.737, blue: 1.000) // #D0BCFF (Primary lavender)
    public static let onPrimary                = Color(red: 0.220, green: 0.118, blue: 0.447) // #381E72 (High-contrast text on primary)
    public static let primaryContainer         = Color(red: 0.310, green: 0.216, blue: 0.545) // #4F378B (Selected state container)
    public static let onPrimaryContainer       = Color(red: 0.918, green: 0.867, blue: 1.000) // #EADDFF (Text on primaryContainer)
    public static let secondaryContainer       = Color(red: 0.290, green: 0.267, blue: 0.345) // #4A4458 (Tonal active button container)
    public static let onSecondaryContainer     = Color(red: 0.910, green: 0.871, blue: 0.973) // #E8DEF8 (Text on secondaryContainer)
    public static let accentViolet             = Color(red: 0.600, green: 0.467, blue: 0.961) // #9977F5 (Sequencer auto-hits & secondary violet)

    // Official Material 3 Dark typography & outline roles
    public static let onSurface                = Color(red: 0.902, green: 0.878, blue: 0.914) // #E6E0E9
    public static let onSurfaceVariant         = Color(red: 0.792, green: 0.769, blue: 0.816) // #CAC4D0
    public static let onSurfaceMuted           = Color(red: 0.576, green: 0.561, blue: 0.600) // #938F99
    public static let outline                  = Color(red: 0.576, green: 0.561, blue: 0.600) // #938F99
    public static let outlineVariant           = Color(red: 0.286, green: 0.271, blue: 0.310) // #49454F
    public static let error                    = Color(red: 0.949, green: 0.722, blue: 0.710) // #F2B8B5
    public static let errorContainer           = Color(red: 0.549, green: 0.114, blue: 0.094) // #8C1D18

    // Material 3 Expressive Shape Scale
    public static let radiusSmall: CGFloat     = 10
    public static let radiusMedium: CGFloat    = 14
    public static let radiusLarge: CGFloat     = 22

    // Compatibility aliases
    public static let textPrimary              = onSurface
    public static let textSecondary            = onSurfaceVariant
    public static let textMuted                = onSurfaceMuted
    public static let danger                   = error
}

/// Clean Material 3 brand lockup: Circular crossed-drumsticks emblem + crisp "DrumXY" wordmark.
public struct DrumXYLogoMark: View {
    public var compact: Bool = false

    public init(compact: Bool = false) {
        self.compact = compact
    }

    public var body: some View {
        HStack(spacing: compact ? 5 : 7) {
            ZStack {
                Circle()
                    .fill(DrumXYTheme.primaryContainer)
                    .frame(width: compact ? 20 : 24, height: compact ? 20 : 24)
                CrossedDrumsticksGlyph()
                    .frame(width: compact ? 12 : 14, height: compact ? 12 : 14)
            }

            HStack(spacing: 0) {
                Text("Drum")
                    .font(.system(size: compact ? 13 : 15, weight: .bold))
                    .foregroundColor(DrumXYTheme.onSurface)
                Text("XY")
                    .font(.system(size: compact ? 13 : 15, weight: .bold))
                    .foregroundColor(DrumXYTheme.primary)
            }
        }
    }
}

/// Minimalist geometric crossed drumsticks glyph (no fake letter-shaped sticks).
public struct CrossedDrumsticksGlyph: View {
    public init() {}

    public var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let inset: CGFloat = w * 0.14

            func stick(from p1: CGPoint, to p2: CGPoint, color: Color) {
                var path = Path()
                path.move(to: p1)
                path.addLine(to: p2)
                ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: max(1.6, w * 0.15), lineCap: .round))
                let r = max(1.3, w * 0.12)
                ctx.fill(Path(ellipseIn: CGRect(x: p2.x - r, y: p2.y - r, width: r * 2, height: r * 2)), with: .color(DrumXYTheme.onPrimaryContainer))
            }

            stick(from: CGPoint(x: inset, y: h - inset), to: CGPoint(x: w - inset, y: inset), color: DrumXYTheme.primary)
            stick(from: CGPoint(x: w - inset, y: h - inset), to: CGPoint(x: inset, y: inset), color: DrumXYTheme.onPrimaryContainer)
        }
    }
}

/// Clean Material 3 Expressive card title (bold sentence-case SF Pro).
public struct SectionHeaderLabel: View {
    public let title: String
    public var trailing: String? = nil

    public init(_ title: String, trailing: String? = nil) {
        self.title = title
        self.trailing = trailing
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(DrumXYTheme.onSurface)
            Spacer()
            if let trailing, !trailing.isEmpty {
                Text(trailing)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(DrumXYTheme.onSurfaceMuted)
                    .lineLimit(1)
            }
        }
    }
}
