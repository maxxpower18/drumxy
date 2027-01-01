import SwiftUI

/// Horizontal quick-access strip for all 20 renameable pattern slots (Requirement 12).
/// Borderless Material 3 tonal pills with quiet numeric index and context menu actions.
public struct SlotStripView: View {
    @ObservedObject public var vm: DrumXYViewModel
    @State private var renamingSlotIndex: Int? = nil
    @State private var renameText: String = ""

    public init(vm: DrumXYViewModel) {
        self.vm = vm
    }

    public var body: some View {
        HStack(spacing: 8) {
            Text("Slots")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(DrumXYTheme.onSurfaceMuted)
                .padding(.leading, 12)

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(vm.slots) { slot in
                            let selected = (slot.index == vm.activeSlotIndex)
                            Button {
                                vm.selectSlot(slot.index)
                            } label: {
                                HStack(spacing: 5) {
                                    Text("\(slot.index + 1)")
                                        .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                                        .foregroundColor(selected ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                                    Text(slot.name)
                                        .font(.system(size: 12, weight: selected ? .semibold : .regular))
                                        .foregroundColor(selected ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 11)
                                .frame(height: 28)
                                .background(selected ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainer)
                                .clipShape(Capsule())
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
                    .padding(.vertical, 6)
                }
                .onChange(of: vm.activeSlotIndex) { _, newIdx in
                    withAnimation(.easeOut(duration: 0.16)) {
                        proxy.scrollTo(newIdx, anchor: .center)
                    }
                }
            }

            Button {
                renamingSlotIndex = vm.activeSlotIndex
                renameText = vm.activeSlot.name
            } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(DrumXYTheme.onSurfaceVariant)
                    .frame(width: 28, height: 28)
                    .background(DrumXYTheme.surfaceContainer)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, 12)
            .accessibilityLabel("Rename Active Slot")
        }
        .background(DrumXYTheme.background)
        .overlay(
            Rectangle()
                .fill(DrumXYTheme.outlineVariant)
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
