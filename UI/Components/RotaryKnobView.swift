import SwiftUI

/// Hardware-grade precision rotary knob: vertical drag, thin purple arc, numeric % readout,
/// and double-tap to reset to pattern default (Requirements 2 & 11).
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
        VStack(spacing: 4) {
            ZStack {
                // Background track arc (270 deg)
                Circle()
                    .trim(from: 0.125, to: 0.875)
                    .stroke(DrumXYTheme.hairline, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(90))

                // Pattern default marker tick
                Circle()
                    .trim(from: max(0.125, 0.125 + defaultValue * 0.75 - 0.008),
                          to: min(0.875, 0.125 + defaultValue * 0.75 + 0.008))
                    .stroke(DrumXYTheme.textMuted, style: StrokeStyle(lineWidth: 4.5, lineCap: .butt))
                    .rotationEffect(.degrees(90))

                // Active value arc
                Circle()
                    .trim(from: 0.125, to: 0.125 + max(0.004, value) * 0.75)
                    .stroke(isAtDefault ? DrumXYTheme.purple : DrumXYTheme.purpleBright,
                            style: StrokeStyle(lineWidth: 2.8, lineCap: .round))
                    .rotationEffect(.degrees(90))

                // Inner precision dial cap
                Circle()
                    .fill(DrumXYTheme.surfaceElevated)
                    .overlay(
                        Circle().stroke(DrumXYTheme.hairline, lineWidth: 1)
                    )
                    .padding(7)

                // Indicator needle
                Rectangle()
                    .fill(DrumXYTheme.textPrimary)
                    .frame(width: 1.5, height: 10)
                    .offset(y: -11)
                    .rotationEffect(.degrees(-135 + value * 270))
            }
            .frame(width: 48, height: 48)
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

            Text(title.uppercased())
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .tracking(0.8)
                .foregroundColor(DrumXYTheme.textSecondary)
                .lineLimit(1)

            Text(formattedValue)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(isAtDefault ? DrumXYTheme.textSecondary : DrumXYTheme.purpleBright)
        }
        .frame(minWidth: 58)
        .accessibilityLabel("\(title) \(formattedValue)")
    }
}
