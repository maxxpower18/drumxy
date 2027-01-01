import SwiftUI

/// Material 3 Dark Top App Bar (Requirements 9 & 10):
/// Stays pinned and uncluttered even when REM DAW resizes the AUv3 window.
public struct TopBarView: View {
    @ObservedObject public var vm: DrumXYViewModel
    public var isCompactWidth: Bool

    public init(vm: DrumXYViewModel, isCompactWidth: Bool) {
        self.vm = vm
        self.isCompactWidth = isCompactWidth
    }

    public var body: some View {
        HStack(spacing: isCompactWidth ? 6 : 10) {
            // Brand mark + Preset Library button
            Button {
                vm.showPresetSheet = true
            } label: {
                HStack(spacing: 8) {
                    DrumXYLogoMark(compact: isCompactWidth)
                    if !isCompactWidth {
                        Rectangle()
                            .fill(DrumXYTheme.outlineVariant)
                            .frame(width: 1, height: 14)
                        Text(vm.currentPresetName)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(DrumXYTheme.onSurfaceVariant)
                            .lineLimit(1)
                            .frame(maxWidth: 136, alignment: .leading)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(DrumXYTheme.onSurfaceMuted)
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(DrumXYTheme.surfaceContainer)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            // Requirement 10: Drummer On/Off pill (passes timeline MIDI through when bypassed)
            Button {
                vm.setDrummerEnabled(!vm.drummerEnabled)
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(vm.drummerEnabled ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                        .frame(width: 7, height: 7)
                    Text(vm.drummerEnabled ? (isCompactWidth ? "On" : "Drummer On") : (isCompactWidth ? "Off" : "Bypassed"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(vm.drummerEnabled ? DrumXYTheme.onSecondaryContainer : DrumXYTheme.onSurfaceMuted)
                }
                .padding(.horizontal, 11)
                .frame(height: 32)
                .background(vm.drummerEnabled ? DrumXYTheme.secondaryContainer : DrumXYTheme.surfaceContainer)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            // Requirement 9: 4B / 8B selector + Material 3 Filled Primary Drag MIDI pill
            HStack(spacing: 6) {
                HStack(spacing: 2) {
                    barToggleButton(4)
                    barToggleButton(8)
                }
                .padding(3)
                .background(DrumXYTheme.surfaceContainer)
                .clipShape(Capsule())

                MIDIDragHandle(label: isCompactWidth ? "MIDI" : "Drag MIDI", accent: true) {
                    vm.currentExportMIDIData()
                }
                .fixedSize()
            }

            Spacer(minLength: 4)

            // Material 3 Pill Segmented Page Navigation
            HStack(spacing: 2) {
                ForEach(DrumXYPage.allCases) { page in
                    let selected = (vm.activePage == page)
                    Button {
                        vm.activePage = page
                    } label: {
                        HStack(spacing: 5) {
                            Text(tabTitle(page))
                                .font(.system(size: 12, weight: selected ? .semibold : .medium))
                                .foregroundColor(selected ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
                            if page == .song && vm.song.isEnabled {
                                Circle()
                                    .fill(DrumXYTheme.primary)
                                    .frame(width: 5, height: 5)
                            }
                        }
                        .padding(.horizontal, isCompactWidth ? 9 : 13)
                        .frame(height: 28)
                        .background(selected ? DrumXYTheme.primaryContainer : Color.clear)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(DrumXYTheme.surfaceContainer)
            .clipShape(Capsule())

            // Presets shortcut in compact mode
            if isCompactWidth {
                Button {
                    vm.showPresetSheet = true
                } label: {
                    Image(systemName: "folder")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .frame(width: 32, height: 32)
                        .background(DrumXYTheme.surfaceContainer)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(DrumXYTheme.surfaceBar)
        .overlay(
            Rectangle()
                .fill(DrumXYTheme.outlineVariant)
                .frame(height: 1),
            alignment: .bottom
        )
    }

    private func barToggleButton(_ bars: Int) -> some View {
        let active = (vm.exportBarCount == bars)
        return Button {
            vm.setExportBarCount(bars)
        } label: {
            Text("\(bars)B")
                .font(.system(size: 11.5, weight: active ? .semibold : .medium).monospacedDigit())
                .foregroundColor(active ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceMuted)
                .padding(.horizontal, 8)
                .frame(height: 26)
                .background(active ? DrumXYTheme.primaryContainer : Color.clear)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func tabTitle(_ page: DrumXYPage) -> String {
        if isCompactWidth {
            switch page {
            case .drummer: return "Drums"
            case .sequencer: return "Seq"
            case .kitMap: return "Kit"
            case .song: return "Song"
            }
        }
        return page.rawValue
    }
}
