import SwiftUI

/// Pure black (#000000) & precision studio purple design system for DrumXY by maxxpower18.
public enum DrumXYTheme {
    // Pure black canvas & disciplined obsidian surfaces
    public static let background      = Color(red: 0.0, green: 0.0, blue: 0.0)             // #000000
    public static let surface         = Color(red: 0.043, green: 0.043, blue: 0.055)     // #0B0B0E
    public static let surfaceElevated = Color(red: 0.075, green: 0.072, blue: 0.094)     // #131218
    public static let surfaceSubtle   = Color(red: 0.027, green: 0.027, blue: 0.035)     // #070709

    // Crisp 1px architectural hairlines
    public static let hairline        = Color(red: 0.145, green: 0.133, blue: 0.188)     // #252230
    public static let hairlineStrong  = Color(red: 0.240, green: 0.210, blue: 0.320)     // #3D3652

    // Signature studio purple palette
    public static let purple          = Color(red: 0.576, green: 0.200, blue: 0.918)     // #9333EA
    public static let purpleBright    = Color(red: 0.753, green: 0.518, blue: 0.988)     // #C084FC
    public static let purpleDeep      = Color(red: 0.345, green: 0.110, blue: 0.529)     // #581C87
    public static let purpleTint      = Color(red: 0.576, green: 0.200, blue: 0.918).opacity(0.15)

    // Typography & neutral indicators
    public static let textPrimary     = Color(red: 0.955, green: 0.955, blue: 0.975)     // #F4F4F9
    public static let textSecondary   = Color(red: 0.560, green: 0.545, blue: 0.620)     // #8F8B9E
    public static let textMuted       = Color(red: 0.350, green: 0.335, blue: 0.405)     // #595567
    public static let danger          = Color(red: 0.85, green: 0.26, blue: 0.36)
    public static let activeWhite     = Color.white

    public static let cornerSmall: CGFloat = 4
    public static let cornerMedium: CGFloat = 6
}

/// Custom vector brand mark: "DRUM" + drumstick-crafted "X" and "Y" (Requirement 14).
public struct DrumXYLogoMark: View {
    public var compact: Bool = false

    public init(compact: Bool = false) {
        self.compact = compact
    }

    public var body: some View {
        HStack(spacing: compact ? 3 : 5) {
            Text("DRUM")
                .font(.system(size: compact ? 12 : 14, weight: .bold, design: .default))
                .tracking(compact ? 1.5 : 2.2)
                .foregroundColor(DrumXYTheme.textPrimary)

            DrumstickXYGlyph()
                .frame(width: compact ? 24 : 30, height: compact ? 14 : 17)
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
            let xLeft: CGFloat = 1
            let xMid: CGFloat = w * 0.44
            let yLeft: CGFloat = w * 0.54
            let yRight: CGFloat = w - 1
            let top: CGFloat = 2
            let bot: CGFloat = h - 2

            func drawStick(from p1: CGPoint, to p2: CGPoint, color: Color, tipRadius: CGFloat) {
                var path = Path()
                path.move(to: p1)
                path.addLine(to: p2)
                ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
                let tipRect = CGRect(x: p2.x - tipRadius, y: p2.y - tipRadius, width: tipRadius * 2, height: tipRadius * 2)
                ctx.fill(Path(ellipseIn: tipRect), with: .color(DrumXYTheme.purpleBright))
            }

            // "X": Two crossed drumsticks with tips at top corners
            drawStick(from: CGPoint(x: xLeft, y: bot), to: CGPoint(x: xMid, y: top), color: DrumXYTheme.purple, tipRadius: 1.9)
            drawStick(from: CGPoint(x: xMid, y: bot), to: CGPoint(x: xLeft, y: top), color: DrumXYTheme.purpleBright, tipRadius: 1.9)

            // "Y": Full right-to-bottom stick + upper-left stick meeting at center fork
            let yCenter = CGPoint(x: (yLeft + yRight) * 0.5, y: h * 0.52)
            drawStick(from: CGPoint(x: yCenter.x, y: bot), to: CGPoint(x: yCenter.x, y: yCenter.y), color: DrumXYTheme.purple, tipRadius: 0.01)
            drawStick(from: yCenter, to: CGPoint(x: yLeft, y: top), color: DrumXYTheme.purpleBright, tipRadius: 1.9)
            drawStick(from: yCenter, to: CGPoint(x: yRight, y: top), color: DrumXYTheme.purple, tipRadius: 1.9)
        }
    }
}

public struct SectionHeaderLabel: View {
    public let title: String
    public var trailing: String? = nil

    public init(_ title: String, trailing: String? = nil) {
        self.title = title
        self.trailing = trailing
    }

    public var body: some View {
        HStack(spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .tracking(1.4)
                .foregroundColor(DrumXYTheme.textSecondary)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(DrumXYTheme.purpleBright)
            }
        }
    }
}
