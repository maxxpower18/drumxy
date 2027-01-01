import SwiftUI

/// Material 3 Dark precision rotary knob: vertical drag, clean lavender value arc,
/// tonal matte dial cap, tabular numeric readout, and double-tap reset (Requirements 2 & 11).
public struct RotaryKnobView: View {
    public let title: String
    @Binding public var value: Double
    public let defaultValue: Double
    public var valueFormatter: ((Double) -> String)? = nil
    public var onResetToDefault: () -> Void

    @State private var dragStartValue: Double? = nil

    public init(title: String,
                value: Binding<Double>,
                defaultValue: Double,
                valueFormatter: ((Double) -> String)? = nil,
                onResetToDefault: @escaping () -> Void) {
        self.title = title
        self._value = value
        self.defaultValue = defaultValue
        self.valueFormatter = valueFormatter
        self.onResetToDefault = onResetToDefault
    }

    private var formattedValue: String {
        if let f = valueFormatter { return f(value) }
        return "\(Int((value * 100.0).rounded()))%"
    }

    private var isAtDefault: Bool {
        abs(value - defaultValue) < 0.015
    }

    public var body: some View {
        VStack(spacing: 5) {
            ZStack {
                // Background track arc (270 deg)
                Circle()
                    .trim(from: 0.125, to: 0.875)
                    .stroke(DrumXYTheme.surfaceContainerHighest, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .rotationEffect(.degrees(90))

                // Subtle pattern default marker tick
                Circle()
                    .trim(from: max(0.125, 0.125 + defaultValue * 0.75 - 0.008),
                          to: min(0.875, 0.125 + defaultValue * 0.75 + 0.008))
                    .stroke(DrumXYTheme.onSurfaceMuted, style: StrokeStyle(lineWidth: 5.5, lineCap: .butt))
                    .rotationEffect(.degrees(90))

                // Active value arc
                Circle()
                    .trim(from: 0.125, to: 0.125 + max(0.006, value) * 0.75)
                    .stroke(isAtDefault ? DrumXYTheme.accentViolet : DrumXYTheme.primary,
                            style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .rotationEffect(.degrees(90))

                // Matte tonal dial cap (no border ring)
                Circle()
                    .fill(DrumXYTheme.surfaceContainerHigh)
                    .padding(8)

                // Clean indicator notch
                RoundedRectangle(cornerRadius: 1)
                    .fill(DrumXYTheme.onSurface)
                    .frame(width: 2, height: 10)
                    .offset(y: -12)
                    .rotationEffect(.degrees(-135 + value * 270))
            }
            .frame(width: 54, height: 54)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { gesture in
                        if dragStartValue == nil {
                            dragStartValue = value
                        }
                        let base = dragStartValue ?? value
                        let delta = -Double(gesture.translation.height) / 140.0
                        value = max(0.0, min(1.0, base + delta))
                    }
                    .onEnded { _ in
                        dragStartValue = nil
                    }
            )
            .onTapGesture(count: 2) {
                onResetToDefault()
            }

            VStack(spacing: 1) {
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(DrumXYTheme.onSurface)
                    .lineLimit(1)

                Text(formattedValue)
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundColor(isAtDefault ? DrumXYTheme.onSurfaceMuted : DrumXYTheme.primary)
            }
        }
        .frame(minWidth: 64)
        .accessibilityLabel("\(title) \(formattedValue)")
    }
}
