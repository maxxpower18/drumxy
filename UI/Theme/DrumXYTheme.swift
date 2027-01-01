import SwiftUI

/// Material 3 Dark + Purple design system on a pure #000000 OLED canvas for DrumXY by maxxpower18.
/// Built around tonal surface elevation, restrained purple focal roles, and native SF Pro typography
/// (no box-in-box border soup, no monospace costume, no neon saturation overload).
public enum DrumXYTheme {
    // Pure black OLED canvas & Material 3 tonal surface container hierarchy
    public static let background               = Color(red: 0.000, green: 0.000, blue: 0.000) // #000000
    public static let surfaceBar               = Color(red: 0.043, green: 0.039, blue: 0.059) // #0B0A0F (App bars / docks)
    public static let surfaceContainerLow      = Color(red: 0.067, green: 0.063, blue: 0.086) // #111016 (Primary panels)
    public static let surfaceContainer         = Color(red: 0.094, green: 0.086, blue: 0.118) // #18161E (Cards / list surfaces)
    public static let surfaceContainerHigh     = Color(red: 0.133, green: 0.122, blue: 0.169) // #221F2B (Chips / segmented tracks)
    public static let surfaceContainerHighest  = Color(red: 0.180, green: 0.165, blue: 0.227) // #2E2A3A (Slider tracks / dial tracks)

    // Material 3 Dark Purple semantic role pairs
    public static let primary                  = Color(red: 0.816, green: 0.737, blue: 1.000) // #D0BCFF (Primary lavender focal accent)
    public static let onPrimary                = Color(red: 0.133, green: 0.000, blue: 0.365) // #22005D (High-contrast text on primary)
    public static let primaryContainer         = Color(red: 0.310, green: 0.216, blue: 0.545) // #4F378B (Selected chips / active tabs)
    public static let onPrimaryContainer       = Color(red: 0.929, green: 0.886, blue: 1.000) // #EDE2FF (Text on primaryContainer)
    public static let secondaryContainer       = Color(red: 0.200, green: 0.176, blue: 0.255) // #332D41 (Tonal active buttons)
    public static let onSecondaryContainer     = Color(red: 0.910, green: 0.871, blue: 0.973) // #E8DEF8 (Text on secondaryContainer)
    public static let accentViolet             = Color(red: 0.620, green: 0.482, blue: 1.000) // #9E7BFF (Sequencer auto-hits & logo sticks)

    // Neutral typography & restrained functional outlines
    public static let onSurface                = Color(red: 0.925, green: 0.906, blue: 0.949) // #ECE7F2
    public static let onSurfaceVariant         = Color(red: 0.663, green: 0.627, blue: 0.714) // #A9A0B6
    public static let onSurfaceMuted           = Color(red: 0.451, green: 0.424, blue: 0.494) // #736C7E
    public static let outline                  = Color(red: 0.302, green: 0.275, blue: 0.361) // #4D465C (Functional button borders only)
    public static let outlineVariant           = Color(red: 0.157, green: 0.141, blue: 0.200) // #282433 (Quiet section dividers)
    public static let error                    = Color(red: 0.949, green: 0.722, blue: 0.710) // #F2B8B5
    public static let errorContainer           = Color(red: 0.361, green: 0.106, blue: 0.094) // #5C1B18

    // Material 3 Shape Scale
    public static let radiusSmall: CGFloat     = 8
    public static let radiusMedium: CGFloat    = 12
    public static let radiusLarge: CGFloat     = 16

    // Compatibility aliases so any internal references stay clean
    public static let textPrimary              = onSurface
    public static let textSecondary            = onSurfaceVariant
    public static let textMuted                = onSurfaceMuted
    public static let danger                   = error
}

/// Custom vector brand mark: "Drum" + drumstick-crafted "X" and "Y".
public struct DrumXYLogoMark: View {
    public var compact: Bool = false

    public init(compact: Bool = false) {
        self.compact = compact
    }

    public var body: some View {
        HStack(spacing: compact ? 3 : 4) {
            Text("Drum")
                .font(.system(size: compact ? 13 : 15, weight: .semibold, design: .default))
                .foregroundColor(DrumXYTheme.onSurface)

            DrumstickXYGlyph()
                .frame(width: compact ? 22 : 27, height: compact ? 13 : 16)
        }
    }
}

/// Precision vector drumsticks forming the letters "X" and "Y".
public struct DrumstickXYGlyph: View {
    public init() {}

    public var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let xLeft: CGFloat = 1.5
            let xMid: CGFloat = w * 0.44
            let yLeft: CGFloat = w * 0.54
            let yRight: CGFloat = w - 1.5
            let top: CGFloat = 2
            let bot: CGFloat = h - 2

            func drawStick(from p1: CGPoint, to p2: CGPoint, color: Color, tipRadius: CGFloat) {
                var path = Path()
                path.move(to: p1)
                path.addLine(to: p2)
                ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
                if tipRadius > 0.1 {
                    let tipRect = CGRect(x: p2.x - tipRadius, y: p2.y - tipRadius, width: tipRadius * 2, height: tipRadius * 2)
                    ctx.fill(Path(ellipseIn: tipRect), with: .color(DrumXYTheme.primary))
                }
            }

            // "X": Two crossed drumsticks with tips at top corners
            drawStick(from: CGPoint(x: xLeft, y: bot), to: CGPoint(x: xMid, y: top), color: DrumXYTheme.accentViolet, tipRadius: 1.8)
            drawStick(from: CGPoint(x: xMid, y: bot), to: CGPoint(x: xLeft, y: top), color: DrumXYTheme.primary, tipRadius: 1.8)

            // "Y": Stem + upper-left & upper-right drumsticks meeting at fork
            let yCenter = CGPoint(x: (yLeft + yRight) * 0.5, y: h * 0.52)
            drawStick(from: CGPoint(x: yCenter.x, y: bot), to: CGPoint(x: yCenter.x, y: yCenter.y), color: DrumXYTheme.accentViolet, tipRadius: 0)
            drawStick(from: yCenter, to: CGPoint(x: yLeft, y: top), color: DrumXYTheme.primary, tipRadius: 1.8)
            drawStick(from: yCenter, to: CGPoint(x: yRight, y: top), color: DrumXYTheme.accentViolet, tipRadius: 1.8)
        }
    }
}

/// Clean Material 3 section title (sentence case SF Pro, no ALL-CAPS monospace spam).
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
                .font(.system(size: 13, weight: .semibold, design: .default))
                .foregroundColor(DrumXYTheme.onSurface)
            Spacer()
            if let trailing, !trailing.isEmpty {
                Text(trailing)
                    .font(.system(size: 11.5, weight: .medium, design: .default))
                    .foregroundColor(DrumXYTheme.onSurfaceVariant)
                    .lineLimit(1)
            }
        }
    }
}
