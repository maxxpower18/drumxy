import SwiftUI

/// Material 3 Dark Modal Preset & Kit Map Library (Requirement 15).
public struct PresetSheetView: View {
    @ObservedObject public var vm: DrumXYViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: Int = 0 // 0 = Sessions, 1 = Kit Maps
    @State private var saveName: String = ""

    public init(vm: DrumXYViewModel) {
        self.vm = vm
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Sheet Header
            HStack(spacing: 10) {
                DrumXYLogoMark(compact: true)
                Text("Library")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DrumXYTheme.onSurface)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("Done")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(DrumXYTheme.primary)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(DrumXYTheme.secondaryContainer)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .background(DrumXYTheme.surfaceBar)
            .overlay(Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1), alignment: .bottom)

            // Material 3 Pill Segmented Tab Switcher
            HStack(spacing: 3) {
                tabButton("Overall Presets", index: 0)
                tabButton("Kit Maps", index: 1)
            }
            .padding(3)
            .background(DrumXYTheme.surfaceContainer)
            .clipShape(Capsule())
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            // Save New Input Bar
            HStack(spacing: 8) {
                TextField(selectedTab == 0 ? "New preset name..." : "New kit map name...", text: $saveName)
                    .font(.system(size: 13))
                    .foregroundColor(DrumXYTheme.onSurface)
                    .padding(.horizontal, 14)
                    .frame(height: 38)
                    .background(DrumXYTheme.surfaceContainerHigh)
                    .clipShape(Capsule())

                let isEmpty = saveName.trimmingCharacters(in: .whitespaces).isEmpty
                Button {
                    if selectedTab == 0 {
                        vm.saveCurrentPreset(named: saveName)
                    } else {
                        vm.saveCurrentKitMap(named: saveName)
                    }
                    saveName = ""
                } label: {
                    Text(selectedTab == 0 ? "Save Preset" : "Save Kit Map")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(isEmpty ? DrumXYTheme.onSurfaceMuted : DrumXYTheme.onPrimary)
                        .padding(.horizontal, 16)
                        .frame(height: 38)
                        .background(isEmpty ? DrumXYTheme.surfaceContainer : DrumXYTheme.primary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)

            // Grouped List Content
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 14) {
                    if selectedTab == 0 {
                        presetListContent
                    } else {
                        kitMapListContent
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
        }
        .background(DrumXYTheme.background)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var presetListContent: some View {
        if !vm.userPresets.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeaderLabel("User Presets", trailing: "\(vm.userPresets.count)")
                    .padding(.horizontal, 4)

                VStack(spacing: 0) {
                    ForEach(Array(vm.userPresets.enumerated()), id: \.element.id) { idx, preset in
                        let current = (vm.currentPresetName == preset.name)
                        HStack(spacing: 10) {
                            Button {
                                vm.applyPreset(preset)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name)
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundColor(current ? DrumXYTheme.primary : DrumXYTheme.onSurface)
                                    Text("20 Slots · \(preset.song.blocks.count) Song Blocks · \(preset.kitMap.name)")
                                        .font(.system(size: 11.5))
                                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)

                            Button {
                                vm.deleteUserPreset(preset)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 12))
                                    .foregroundColor(DrumXYTheme.error)
                                    .frame(width: 30, height: 30)
                                    .background(DrumXYTheme.surfaceContainerHigh)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(current ? DrumXYTheme.secondaryContainer.opacity(0.6) : Color.clear)

                        if idx + 1 < vm.userPresets.count {
                            Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1).padding(.leading, 14)
                        }
                    }
                }
                .background(DrumXYTheme.surfaceContainerLow)
                .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
            }
        }

        VStack(alignment: .leading, spacing: 8) {
            SectionHeaderLabel("Factory Sessions", trailing: "\(PresetStore.factoryPresets.count)")
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(PresetStore.factoryPresets.enumerated()), id: \.element.id) { idx, preset in
                    let current = (vm.currentPresetName == preset.name)
                    Button {
                        vm.applyPreset(preset)
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(preset.name)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundColor(current ? DrumXYTheme.primary : DrumXYTheme.onSurface)
                                Text(preset.slots.first?.genre.rawValue ?? "Session")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(DrumXYTheme.onSurfaceVariant)
                            }
                            Spacer()
                            Text(current ? "Active" : "Load")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(current ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
                                .padding(.horizontal, 10)
                                .frame(height: 26)
                                .background(current ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainerHigh)
                                .clipShape(Capsule())
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(current ? DrumXYTheme.secondaryContainer.opacity(0.6) : Color.clear)
                    }
                    .buttonStyle(.plain)

                    if idx + 1 < PresetStore.factoryPresets.count {
                        Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1).padding(.leading, 14)
                    }
                }
            }
            .background(DrumXYTheme.surfaceContainerLow)
            .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
        }
    }

    @ViewBuilder
    private var kitMapListContent: some View {
        if !vm.userKitMaps.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeaderLabel("User Kit Maps", trailing: "\(vm.userKitMaps.count)")
                    .padding(.horizontal, 4)

                VStack(spacing: 0) {
                    ForEach(Array(vm.userKitMaps.enumerated()), id: \.element.id) { idx, map in
                        let current = (vm.kitMap.name == map.name)
                        HStack(spacing: 10) {
                            Button {
                                vm.applyKitMap(map)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(map.name)
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundColor(current ? DrumXYTheme.primary : DrumXYTheme.onSurface)
                                    Text("MIDI Ch \(map.midiChannel + 1) · Middle C = \(map.middleCIsC3 ? "C3" : "C4")")
                                        .font(.system(size: 11.5).monospacedDigit())
                                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)

                            Button {
                                vm.deleteUserKitMap(map)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 12))
                                    .foregroundColor(DrumXYTheme.error)
                                    .frame(width: 30, height: 30)
                                    .background(DrumXYTheme.surfaceContainerHigh)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(current ? DrumXYTheme.secondaryContainer.opacity(0.6) : Color.clear)

                        if idx + 1 < vm.userKitMaps.count {
                            Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1).padding(.leading, 14)
                        }
                    }
                }
                .background(DrumXYTheme.surfaceContainerLow)
                .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
            }
        }

        VStack(alignment: .leading, spacing: 8) {
            SectionHeaderLabel("Factory OneShot Kit Maps", trailing: "\(KitMap.factoryKitMaps.count)")
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(KitMap.factoryKitMaps.enumerated()), id: \.element.id) { idx, map in
                    let current = (vm.kitMap.name == map.name)
                    Button {
                        vm.applyKitMap(map)
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(map.name)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundColor(current ? DrumXYTheme.primary : DrumXYTheme.onSurface)
                                Text("MIDI Ch \(map.midiChannel + 1) · Klevgrand OneShot")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(DrumXYTheme.onSurfaceVariant)
                            }
                            Spacer()
                            Text(current ? "Active" : "Load")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(current ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
                                .padding(.horizontal, 10)
                                .frame(height: 26)
                                .background(current ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainerHigh)
                                .clipShape(Capsule())
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(current ? DrumXYTheme.secondaryContainer.opacity(0.6) : Color.clear)
                    }
                    .buttonStyle(.plain)

                    if idx + 1 < KitMap.factoryKitMaps.count {
                        Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1).padding(.leading, 14)
                    }
                }
            }
            .background(DrumXYTheme.surfaceContainerLow)
            .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
        }
    }

    private func tabButton(_ title: String, index: Int) -> some View {
        let active = (selectedTab == index)
        return Button {
            selectedTab = index
        } label: {
            Text(title)
                .font(.system(size: 12.5, weight: active ? .semibold : .medium))
                .foregroundColor(active ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
                .frame(maxWidth: .infinity)
                .frame(height: 32)
                .background(active ? DrumXYTheme.primaryContainer : Color.clear)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
