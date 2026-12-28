import SwiftUI

/// Auditionable interactive studio piano keyboard for the Kit Map page (Requirement 7).
/// Tapping any key auditions OneShot live through AUv3 MIDI Out, and optionally assigns that key to the selected drum part.
public struct PianoKeyboardView: View {
    public let assignedNote: Int
    public let middleCIsC3: Bool
    public let noteLabelProvider: (Int) -> String
    public let onKeyTapped: (Int) -> Void

    private let minNote = 24 // C0 (C3=60) / C1 (C4=60)
    private let maxNote = 84 // C5 (C3=60) / C6 (C4=60)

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
        let whiteKeyW: CGFloat = 28
        let blackKeyW: CGFloat = 18
        let totalW = CGFloat(whiteNotes.count) * whiteKeyW

        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: true) {
                ZStack(alignment: .topLeading) {
                    // White keys
                    HStack(spacing: 0) {
                        ForEach(whiteNotes, id: \.self) { note in
                            let isAssigned = (note == assignedNote)
                            Button {
                                onKeyTapped(note)
                            } label: {
                                ZStack(alignment: .bottom) {
                                    Rectangle()
                                        .fill(isAssigned ? DrumXYTheme.purple : Color(red: 0.14, green: 0.14, blue: 0.17))
                                        .overlay(
                                            Rectangle()
                                                .stroke(DrumXYTheme.background, lineWidth: 1)
                                        )
                                    if note % 12 == 0 || isAssigned {
                                        Text(noteLabelProvider(note))
                                            .font(.system(size: 8, weight: isAssigned ? .bold : .medium, design: .monospaced))
                                            .foregroundColor(isAssigned ? .white : DrumXYTheme.textSecondary)
                                            .padding(.bottom, 4)
                                    }
                                }
                                .frame(width: whiteKeyW, height: 74)
                            }
                            .buttonStyle(.plain)
                            .id(note)
                        }
                    }

                    // Black keys overlaid accurately
                    ForEach(Array(whiteNotes.enumerated()), id: \.element) { idx, whiteNote in
                        let sharpNote = whiteNote + 1
                        if sharpNote <= maxNote && Self.isBlack(sharpNote) {
                            let isAssigned = (sharpNote == assignedNote)
                            Button {
                                onKeyTapped(sharpNote)
                            } label: {
                                ZStack(alignment: .bottom) {
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(isAssigned ? DrumXYTheme.purpleBright : DrumXYTheme.background)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 2)
                                                .stroke(isAssigned ? Color.white : DrumXYTheme.hairlineStrong, lineWidth: 1)
                                        )
                                    if isAssigned {
                                        Circle()
                                            .fill(Color.white)
                                            .frame(width: 4, height: 4)
                                            .padding(.bottom, 4)
                                    }
                                }
                                .frame(width: blackKeyW, height: 44)
                            }
                            .buttonStyle(.plain)
                            .offset(x: CGFloat(idx + 1) * whiteKeyW - blackKeyW / 2, y: 0)
                        }
                    }
                }
                .frame(width: totalW, height: 74)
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
        .background(DrumXYTheme.background)
        .overlay(
            RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                .stroke(DrumXYTheme.hairline, lineWidth: 1)
        )
        .cornerRadius(DrumXYTheme.cornerSmall)
    }
}
