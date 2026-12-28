import SwiftUI

/// Horizontal strip for the 20 renameable pattern slots (Requirement 12).
/// Tap to switch slot; long-press or tap pencil button to rename or duplicate.
public struct SlotStripView: View {
    @ObservedObject public var vm: DrumXYViewModel
    @State private var renamingSlotIndex: Int? = nil
    @State private var renameText: String = ""

    public init(vm: DrumXYViewModel) {
        self.vm = vm
    }

    public var body: some View {
        HStack(spacing: 6) {
            Text("SLOTS")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(1.2)
                .foregroundColor(DrumXYTheme.textMuted)
                .padding(.leading, 10)

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(vm.slots) { slot in
                            let selected = (slot.index == vm.activeSlotIndex)
                            Button {
                                vm.selectSlot(slot.index)
                            } label: {
                                HStack(spacing: 4) {
                                    Text(String(format: "%02d", slot.index + 1))
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundColor(selected ? DrumXYTheme.purpleBright : DrumXYTheme.textMuted)
                                    Text(slot.name)
                                        .font(.system(size: 10.5, weight: selected ? .semibold : .regular))
                                        .foregroundColor(selected ? DrumXYTheme.textPrimary : DrumXYTheme.textSecondary)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(selected ? DrumXYTheme.purpleTint : DrumXYTheme.surface)
                                .overlay(
                                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                        .stroke(selected ? DrumXYTheme.purple : DrumXYTheme.hairline, lineWidth: 1)
                                )
                                .cornerRadius(DrumXYTheme.cornerSmall)
                            }
                            .buttonStyle(.plain)
                            .id(slot.index)
                            .contextMenu {
                                Button("Rename Slot") {
                                    renamingSlotIndex = slot.index
                                    renameText = slot.name
                                }
                                Button("Copy Active Slot Here") {
                                    vm.copySlot(from: vm.activeSlotIndex, to: slot.index)
                                }
                                Button("Add to Song Arrangement") {
                                    vm.addSongBlock(slotIndex: slot.index, bars: 4)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 5)
                }
                .onChange(of: vm.activeSlotIndex) { _, newIdx in
                    withAnimation(.easeOut(duration: 0.15)) {
                        proxy.scrollTo(newIdx, anchor: .center)
                    }
                }
            }

            Button {
                renamingSlotIndex = vm.activeSlotIndex
                renameText = vm.activeSlot.name
            } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(DrumXYTheme.textSecondary)
                    .padding(6)
                    .background(DrumXYTheme.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                            .stroke(DrumXYTheme.hairline, lineWidth: 1)
                    )
                    .cornerRadius(DrumXYTheme.cornerSmall)
            }
            .buttonStyle(.plain)
            .padding(.trailing, 10)
        }
        .background(DrumXYTheme.surfaceSubtle)
        .overlay(
            Rectangle()
                .fill(DrumXYTheme.hairline)
                .frame(height: 1),
            alignment: .bottom
        )
        .alert("Rename Pattern Slot", isPresented: Binding(
            get: { renamingSlotIndex != nil },
            set: { if !$0 { renamingSlotIndex = nil } }
        )) {
            TextField("Slot name (e.g. Pre-Chorus)", text: $renameText)
            Button("Save") {
                if let idx = renamingSlotIndex {
                    vm.renameSlot(idx, newName: renameText)
                }
                renamingSlotIndex = nil
            }
            Button("Cancel", role: .cancel) {
                renamingSlotIndex = nil
            }
        }
    }
}
