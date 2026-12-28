import SwiftUI

/// Modal Preset & Kit Map manager (Requirement 15).
public struct PresetSheetView: View {
    @ObservedObject public var vm: DrumXYViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: Int = 0 // 0 = Overall Presets, 1 = Kit Maps
    @State private var saveName: String = ""

    public init(vm: DrumXYViewModel) {
        self.vm = vm
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Sheet Header
            HStack {
                DrumXYLogoMark(compact: true)
                Text("LIBRARY")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundColor(DrumXYTheme.textSecondary)
                Spacer()
                Button("DONE") {
                    dismiss()
                }
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundColor(DrumXYTheme.purpleBright)
            }
            .padding(14)
            .background(DrumXYTheme.surface)
            .overlay(Rectangle().fill(DrumXYTheme.hairline).frame(height: 1), alignment: .bottom)

            // Tab Switcher
            HStack(spacing: 4) {
                tabButton("OVERALL PRESETS", index: 0)
                tabButton("KIT MAPS", index: 1)
            }
            .padding(10)

            // Save New Input Bar
            HStack(spacing: 8) {
                TextField(selectedTab == 0 ? "Preset name..." : "Kit Map name...", text: $saveName)
                    .font(.system(size: 12))
                    .foregroundColor(DrumXYTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(DrumXYTheme.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                            .stroke(DrumXYTheme.hairlineStrong, lineWidth: 1)
                    )
                    .cornerRadius(DrumXYTheme.cornerSmall)

                Button {
                    if selectedTab == 0 {
                        vm.saveCurrentPreset(named: saveName)
                    } else {
                        vm.saveCurrentKitMap(named: saveName)
                    }
                    saveName = ""
                } label: {
                    Text(selectedTab == 0 ? "SAVE PRESET" : "SAVE KIT MAP")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(saveName.trimmingCharacters(in: .whitespaces).isEmpty ? DrumXYTheme.hairline : DrumXYTheme.purple)
                        .cornerRadius(DrumXYTheme.cornerSmall)
                }
                .buttonStyle(.plain)
                .disabled(saveName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)

            // List Content
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 10) {
                    if selectedTab == 0 {
                        presetListContent
                    } else {
                        kitMapListContent
                    }
                }
                .padding(10)
            }
        }
        .background(DrumXYTheme.background)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var presetListContent: some View {
        if !vm.userPresets.isEmpty {
            SectionHeaderLabel("User Presets", trailing: "\(vm.userPresets.count)")
            ForEach(vm.userPresets) { preset in
                HStack {
                    Button {
                        vm.applyPreset(preset)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.name)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(DrumXYTheme.textPrimary)
                            Text("20 Slots · \(preset.song.blocks.count) Song Blocks · \(preset.kitMap.name)")
                                .font(.system(size: 10))
                                .foregroundColor(DrumXYTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)

                    Button {
                        vm.deleteUserPreset(preset)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundColor(DrumXYTheme.danger)
                            .padding(6)
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .background(DrumXYTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                        .stroke(vm.currentPresetName == preset.name ? DrumXYTheme.purple : DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerSmall)
            }
        }

        SectionHeaderLabel("Factory Sessions", trailing: "\(PresetStore.factoryPresets.count)")
        ForEach(PresetStore.factoryPresets) { preset in
            Button {
                vm.applyPreset(preset)
                dismiss()
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(preset.name)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(DrumXYTheme.textPrimary)
                        Text(preset.slots.first?.genre.rawValue ?? "Session")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(DrumXYTheme.purpleBright)
                    }
                    Spacer()
                    Text("LOAD")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(DrumXYTheme.textSecondary)
                }
                .padding(10)
                .background(DrumXYTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                        .stroke(vm.currentPresetName == preset.name ? DrumXYTheme.purple : DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerSmall)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var kitMapListContent: some View {
        if !vm.userKitMaps.isEmpty {
            SectionHeaderLabel("User Kit Maps", trailing: "\(vm.userKitMaps.count)")
            ForEach(vm.userKitMaps) { map in
                HStack {
                    Button {
                        vm.applyKitMap(map)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(map.name)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(DrumXYTheme.textPrimary)
                            Text("MIDI Ch \(map.midiChannel + 1) · \(map.middleCIsC3 ? "C3" : "C4")")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(DrumXYTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)

                    Button {
                        vm.deleteUserKitMap(map)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundColor(DrumXYTheme.danger)
                            .padding(6)
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .background(DrumXYTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                        .stroke(vm.kitMap.name == map.name ? DrumXYTheme.purple : DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerSmall)
            }
        }

        SectionHeaderLabel("Factory OneShot Kit Maps", trailing: "\(KitMap.factoryKitMaps.count)")
        ForEach(KitMap.factoryKitMaps) { map in
            Button {
                vm.applyKitMap(map)
                dismiss()
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(map.name)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(DrumXYTheme.textPrimary)
                        Text("MIDI Ch \(map.midiChannel + 1) · Klevgrand OneShot")
                            .font(.system(size: 10))
                            .foregroundColor(DrumXYTheme.textSecondary)
                    }
                    Spacer()
                    Text("LOAD")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(DrumXYTheme.purpleBright)
                }
                .padding(10)
                .background(DrumXYTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                        .stroke(vm.kitMap.name == map.name ? DrumXYTheme.purple : DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerSmall)
            }
            .buttonStyle(.plain)
        }
    }

    private func tabButton(_ title: String, index: Int) -> some View {
        let active = (selectedTab == index)
        return Button {
            selectedTab = index
        } label: {
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(0.8)
                .foregroundColor(active ? .white : DrumXYTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(active ? DrumXYTheme.purpleTint : DrumXYTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                        .stroke(active ? DrumXYTheme.purple : DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerSmall)
        }
        .buttonStyle(.plain)
    }
}
