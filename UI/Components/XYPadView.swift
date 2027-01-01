import SwiftUI

/// Solid matte Material 3 Dark 2D XY Pad (Simple <-> Complex horizontally, Soft <-> Loud vertically).
/// Styled directly after Material 3 Dark Time Picker surfaces: opaque #2B2930 dial canvas,
/// crisp #49454F guides, solid #D0BCFF puck with #381E72 center, zero glass or leftover rings.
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

            ZStack {
                // Solid matte Material 3 Dark surfaceContainerHigh (#2B2930)
                DrumXYTheme.surfaceContainerHigh

                // Clean architectural 4x4 matte grid & active coordinate guides
                Canvas { ctx, size in
                    let cols = 4
                    let rows = 4
                    for i in 1..<cols {
                        let gx = size.width * CGFloat(i) / CGFloat(cols)
                        var p = Path()
                        p.move(to: CGPoint(x: gx, y: 0))
                        p.addLine(to: CGPoint(x: gx, y: size.height))
                        let color = (i == 2) ? DrumXYTheme.outlineVariant : DrumXYTheme.surfaceContainerHighest
                        ctx.stroke(p, with: .color(color), lineWidth: 1)
                    }
                    for j in 1..<rows {
                        let gy = size.height * CGFloat(j) / CGFloat(rows)
                        var p = Path()
                        p.move(to: CGPoint(x: 0, y: gy))
                        p.addLine(to: CGPoint(x: size.width, y: gy))
                        let color = (j == 2) ? DrumXYTheme.outlineVariant : DrumXYTheme.surfaceContainerHighest
                        ctx.stroke(p, with: .color(color), lineWidth: 1)
                    }

                    // Active lavender coordinate guides
                    var vx = Path()
                    vx.move(to: CGPoint(x: px, y: 0))
                    vx.addLine(to: CGPoint(x: px, y: size.height))
                    ctx.stroke(vx, with: .color(DrumXYTheme.primary.opacity(0.42)), lineWidth: 1.2)

                    var hy = Path()
                    hy.move(to: CGPoint(x: 0, y: py))
                    hy.addLine(to: CGPoint(x: size.width, y: py))
                    ctx.stroke(hy, with: .color(DrumXYTheme.primary.opacity(0.42)), lineWidth: 1.2)
                }

                // Clean cardinal axis labels
                VStack {
                    Text("Loud")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .padding(.top, 8)
                    Spacer()
                    Text("Soft")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .padding(.bottom, 8)
                }
                .allowsHitTesting(false)

                HStack {
                    Text("Simple")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .padding(.leading, 10)
                    Spacer()
                    Text("Complex")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .padding(.trailing, 10)
                }
                .allowsHitTesting(false)

                // Tabular coordinate readout
                VStack {
                    HStack {
                        Spacer()
                        Text("\(Int((xValue * 100).rounded())) · \(Int((yValue * 100).rounded()))")
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundColor(DrumXYTheme.primary)
                            .padding(.top, 8)
                            .padding(.trailing, 10)
                    }
                    Spacer()
                }
                .allowsHitTesting(false)

                // Solid Material 3 Primary Puck (zero glass glow)
                ZStack {
                    Circle()
                        .fill(DrumXYTheme.primaryContainer)
                        .frame(width: 30, height: 30)
                    Circle()
                        .fill(DrumXYTheme.primary)
                        .frame(width: 16, height: 16)
                    Circle()
                        .fill(DrumXYTheme.onPrimary)
                        .frame(width: 5, height: 5)
                }
                .position(x: max(15, min(w - 15, px)), y: max(15, min(h - 15, py)))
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
