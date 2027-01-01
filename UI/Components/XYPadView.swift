import SwiftUI

/// Material 3 Dark tactile 2D XY Pad (Simple <-> Complex horizontally, Soft <-> Loud vertically)
/// with clean cardinal edge-center labels, subtle tonal grid, and double-tap reset.
public struct XYPadView: View {
    @Binding public var xValue: Double
    @Binding public var yValue: Double
    public let defaultX: Double
    public let defaultY: Double
    public let onResetToDefault: () -> Void

    public init(xValue: Binding<Double>,
                yValue: Binding<Double>,
                defaultX: Double,
                defaultY: Double,
                onResetToDefault: @escaping () -> Void) {
        self._xValue = xValue
        self._yValue = yValue
        self.defaultX = defaultX
        self.defaultY = defaultY
        self.onResetToDefault = onResetToDefault
    }

    public var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let h = max(1, geo.size.height)
            let px = CGFloat(xValue) * w
            let py = CGFloat(1.0 - yValue) * h
            let defX = CGFloat(defaultX) * w
            let defY = CGFloat(1.0 - defaultY) * h

            ZStack {
                // Deep obsidian pad surface inside tonal container
                DrumXYTheme.surfaceBar

                // Subtle architectural 4x4 grid, active crosshair & default target ring
                Canvas { ctx, size in
                    let cols = 4
                    let rows = 4
                    for i in 1..<cols {
                        let gx = size.width * CGFloat(i) / CGFloat(cols)
                        var p = Path()
                        p.move(to: CGPoint(x: gx, y: 0))
                        p.addLine(to: CGPoint(x: gx, y: size.height))
                        let color = (i == 2) ? DrumXYTheme.outlineVariant : DrumXYTheme.outlineVariant.opacity(0.45)
                        ctx.stroke(p, with: .color(color), lineWidth: 1)
                    }
                    for j in 1..<rows {
                        let gy = size.height * CGFloat(j) / CGFloat(rows)
                        var p = Path()
                        p.move(to: CGPoint(x: 0, y: gy))
                        p.addLine(to: CGPoint(x: size.width, y: gy))
                        let color = (j == 2) ? DrumXYTheme.outlineVariant : DrumXYTheme.outlineVariant.opacity(0.45)
                        ctx.stroke(p, with: .color(color), lineWidth: 1)
                    }

                    // Active lavender coordinate guides
                    var vx = Path()
                    vx.move(to: CGPoint(x: px, y: 0))
                    vx.addLine(to: CGPoint(x: px, y: size.height))
                    ctx.stroke(vx, with: .color(DrumXYTheme.primary.opacity(0.28)), lineWidth: 1)

                    var hy = Path()
                    hy.move(to: CGPoint(x: 0, y: py))
                    hy.addLine(to: CGPoint(x: size.width, y: py))
                    ctx.stroke(hy, with: .color(DrumXYTheme.primary.opacity(0.28)), lineWidth: 1)

                    // Pattern default ghost ring
                    let defRect = CGRect(x: defX - 4.5, y: defY - 4.5, width: 9, height: 9)
                    ctx.stroke(Path(ellipseIn: defRect), with: .color(DrumXYTheme.onSurfaceMuted.opacity(0.8)), lineWidth: 1.2)
                }

                // Clean sentence-case cardinal axis labels (no boxy pills)
                VStack {
                    Text("Loud")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(DrumXYTheme.onSurfaceMuted)
                        .padding(.top, 8)
                    Spacer()
                    Text("Soft")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(DrumXYTheme.onSurfaceMuted)
                        .padding(.bottom, 8)
                }
                .allowsHitTesting(false)

                HStack {
                    Text("Simple")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(DrumXYTheme.onSurfaceMuted)
                        .padding(.leading, 10)
                    Spacer()
                    Text("Complex")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(DrumXYTheme.onSurfaceMuted)
                        .padding(.trailing, 10)
                }
                .allowsHitTesting(false)

                // Quiet tabular numeric coordinates in top-right corner
                VStack {
                    HStack {
                        Spacer()
                        Text("\(Int((xValue * 100).rounded())) · \(Int((yValue * 100).rounded()))")
                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                            .foregroundColor(DrumXYTheme.primary.opacity(0.85))
                            .padding(.top, 8)
                            .padding(.trailing, 10)
                    }
                    Spacer()
                }
                .allowsHitTesting(false)

                // Tactile Material 3 primary lavender puck
                ZStack {
                    Circle()
                        .fill(DrumXYTheme.primaryContainer.opacity(0.55))
                        .frame(width: 28, height: 28)
                    Circle()
                        .fill(DrumXYTheme.primary)
                        .frame(width: 14, height: 14)
                    Circle()
                        .fill(DrumXYTheme.onPrimary)
                        .frame(width: 4, height: 4)
                }
                .position(x: max(14, min(w - 14, px)), y: max(14, min(h - 14, py)))
                .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusMedium))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let nx = max(0.0, min(1.0, Double(value.location.x / w)))
                        let ny = max(0.0, min(1.0, 1.0 - Double(value.location.y / h)))
                        xValue = nx
                        yValue = ny
                    }
            )
            .onTapGesture(count: 2) {
                onResetToDefault()
            }
        }
    }
}
