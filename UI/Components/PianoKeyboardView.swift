import SwiftUI

/// Material 3 Dark auditionable piano keyboard for the Kit Map page (Requirement 7).
/// Tapping any key auditions OneShot live through AUv3 MIDI Out, and optionally assigns it.
public struct PianoKeyboardView: View {
    public let assignedNote: Int
    public let middleCIsC3: Bool
    public let noteLabelProvider: (Int) -> String
    public let onKeyTapped: (Int) -> Void

    private let minNote = 24
    private let maxNote = 84

    private var whiteNotes: [Int] {
        (minNote...maxNote).filter { !Self.isBlack($0) }
    }

    public init(assignedNote: Int,
                middleCIsC3: Bool,
                noteLabelProvider: @escaping (Int) -> String,
                onKeyTapped: @escaping (Int) -> Void) {
        self.assignedNote = assignedNote
        self.middleCIsC3 = middleCIsC3
        self.noteLabelProvider = noteLabelProvider
        self.onKeyTapped = onKeyTapped
    }

    private static func isBlack(_ note: Int) -> Bool {
        switch note % 12 {
        case 1, 3, 6, 8, 10: return true
        default: return false
        }
    }

    public var body: some View {
        let whiteKeyW: CGFloat = 30
        let blackKeyW: CGFloat = 19
        let totalW = CGFloat(whiteNotes.count) * whiteKeyW

        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: true) {
                ZStack(alignment: .topLeading) {
                    // White keys
                    HStack(spacing: 1) {
                        ForEach(whiteNotes, id: \.self) { note in
                            let isAssigned = (note == assignedNote)
                            Button {
                                onKeyTapped(note)
                            } label: {
                                ZStack(alignment: .bottom) {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(isAssigned ? DrumXYTheme.primary : DrumXYTheme.surfaceContainerHigh)
                                    if note % 12 == 0 || isAssigned {
                                        Text(noteLabelProvider(note))
                                            .font(.system(size: 9, weight: isAssigned ? .bold : .medium).monospacedDigit())
                                            .foregroundColor(isAssigned ? DrumXYTheme.onPrimary : DrumXYTheme.onSurfaceVariant)
                                            .padding(.bottom, 5)
                                    }
                                }
                                .frame(width: whiteKeyW - 1, height: 76)
                            }
                            .buttonStyle(.plain)
                            .id(note)
                        }
                    }

                    // Black keys overlaid cleanly
                    ForEach(Array(whiteNotes.enumerated()), id: \.element) { idx, whiteNote in
                        let sharpNote = whiteNote + 1
                        if sharpNote <= maxNote && Self.isBlack(sharpNote) {
                            let isAssigned = (sharpNote == assignedNote)
                            Button {
                                onKeyTapped(sharpNote)
                            } label: {
                                ZStack(alignment: .bottom) {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(isAssigned ? DrumXYTheme.primary : DrumXYTheme.background)
                                    if isAssigned {
                                        Circle()
                                            .fill(DrumXYTheme.onPrimary)
                                            .frame(width: 5, height: 5)
                                            .padding(.bottom, 6)
                                    }
                                }
                                .frame(width: blackKeyW, height: 46)
                            }
                            .buttonStyle(.plain)
                            .offset(x: CGFloat(idx + 1) * whiteKeyW - blackKeyW / 2, y: 0)
                        }
                    }
                }
                .frame(width: totalW, height: 76)
            }
            .onAppear {
                let target = Self.isBlack(assignedNote) ? max(minNote, assignedNote - 1) : assignedNote
                proxy.scrollTo(target, anchor: .center)
            }
            .onChange(of: assignedNote) { _, newNote in
                let target = Self.isBlack(newNote) ? max(minNote, newNote - 1) : newNote
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo(target, anchor: .center)
                }
            }
        }
        .padding(4)
        .background(DrumXYTheme.background)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusMedium))
    }
}
