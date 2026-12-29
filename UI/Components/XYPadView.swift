import SwiftUI

/// Precision 2D XY Pad (Simple <-> Complex horizontally, Soft <-> Loud vertically)
/// with cardinal edge-center labels (Logic Pro Session Drummer style) and double-tap reset.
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
                // Pure black precision canvas
                Rectangle().fill(DrumXYTheme.background)

                // Architectural 4x4 grid & crosshair
                Canvas { ctx, size in
                    let cols = 4
                    let rows = 4
                    for i in 1..<cols {
                        let gx = size.width * CGFloat(i) / CGFloat(cols)
                        var p = Path()
                        p.move(to: CGPoint(x: gx, y: 0))
                        p.addLine(to: CGPoint(x: gx, y: size.height))
                        ctx.stroke(p, with: .color(i == 2 ? DrumXYTheme.hairlineStrong : DrumXYTheme.hairline.opacity(0.6)), lineWidth: 1)
                    }
                    for j in 1..<rows {
                        let gy = size.height * CGFloat(j) / CGFloat(rows)
                        var p = Path()
                        p.move(to: CGPoint(x: 0, y: gy))
                        p.addLine(to: CGPoint(x: size.width, y: gy))
                        ctx.stroke(p, with: .color(j == 2 ? DrumXYTheme.hairlineStrong : DrumXYTheme.hairline.opacity(0.6)), lineWidth: 1)
                    }

                    // Active coordinate guide lines
                    var vx = Path()
                    vx.move(to: CGPoint(x: px, y: 0))
                    vx.addLine(to: CGPoint(x: px, y: size.height))
                    ctx.stroke(vx, with: .color(DrumXYTheme.purple.opacity(0.45)), lineWidth: 1)

                    var hy = Path()
                    hy.move(to: CGPoint(x: 0, y: py))
                    hy.addLine(to: CGPoint(x: size.width, y: py))
                    ctx.stroke(hy, with: .color(DrumXYTheme.purple.opacity(0.45)), lineWidth: 1)

                    // Pattern default ghost reticle
                    let defRect = CGRect(x: defX - 4, y: defY - 4, width: 8, height: 8)
                    ctx.stroke(Path(ellipseIn: defRect), with: .color(DrumXYTheme.textMuted), lineWidth: 1)
                }

                // Cardinal edge-center axis labels (Top: LOUD, Bottom: SOFT, Left: SIMPLE, Right: COMPLEX)
                VStack {
                    axisLabel("LOUD")
                        .padding(.top, 6)
                    Spacer()
                    axisLabel("SOFT")
                        .padding(.bottom, 6)
                }
                .allowsHitTesting(false)

                HStack {
                    axisLabel("SIMPLE")
                        .padding(.leading, 8)
                    Spacer()
                    axisLabel("COMPLEX")
                        .padding(.trailing, 8)
                }
                .allowsHitTesting(false)

                // Clean numeric readout in top-right corner
                VStack {
                    HStack {
                        Spacer()
                        axisLabel("X:\(Int((xValue * 100).rounded())) Y:\(Int((yValue * 100).rounded()))", highlight: true)
                            .padding(.top, 6)
                            .padding(.trailing, 8)
                    }
                    Spacer()
                }
                .allowsHitTesting(false)

                // Active precision puck
                ZStack {
                    Circle()
                        .stroke(DrumXYTheme.purpleBright, lineWidth: 1.5)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(DrumXYTheme.purple.opacity(0.30)))
                    Circle()
                        .fill(DrumXYTheme.activeWhite)
                        .frame(width: 5, height: 5)
                }
                .position(x: max(11, min(w - 11, px)), y: max(11, min(h - 11, py)))
                .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.cornerMedium))
            .overlay(
                RoundedRectangle(cornerRadius: DrumXYTheme.cornerMedium)
                    .stroke(DrumXYTheme.hairlineStrong, lineWidth: 1)
            )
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

    private func axisLabel(_ text: String, highlight: Bool = false) -> some View {
        Text(text)
            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
            .tracking(1.0)
            .foregroundColor(highlight ? DrumXYTheme.purpleBright : DrumXYTheme.textSecondary)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(DrumXYTheme.background.opacity(0.75))
            .cornerRadius(2)
    }
}
