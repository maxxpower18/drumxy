import SwiftUI

/// Always-pinned Top Bar (Requirement 9 & 10):
/// Stays accessible even if REM DAW resizes the plugin window.
public struct TopBarView: View {
    @ObservedObject public var vm: DrumXYViewModel
    public var isCompactWidth: Bool

    public init(vm: DrumXYViewModel, isCompactWidth: Bool) {
        self.vm = vm
        self.isCompactWidth = isCompactWidth
    }

    public var body: some View {
        HStack(spacing: isCompactWidth ? 6 : 10) {
            // Brand logo + Preset trigger
            Button {
                vm.showPresetSheet = true
            } label: {
                HStack(spacing: 6) {
                    DrumXYLogoMark(compact: isCompactWidth)
                    if !isCompactWidth {
                        Rectangle()
                            .fill(DrumXYTheme.hairline)
                            .frame(width: 1, height: 14)
                        Text(vm.currentPresetName)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(DrumXYTheme.textSecondary)
                            .lineLimit(1)
                            .frame(maxWidth: 120, alignment: .leading)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(DrumXYTheme.textMuted)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(DrumXYTheme.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                        .stroke(DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerSmall)
            }
            .buttonStyle(.plain)

            // Requirement 10: Drummer On/Off toggle (passes timeline MIDI through when OFF)
            Button {
                vm.setDrummerEnabled(!vm.drummerEnabled)
            } label: {
                HStack(spacing: 5) {
                    Circle()
                        .fill(vm.drummerEnabled ? DrumXYTheme.purpleBright : DrumXYTheme.textMuted)
                        .frame(width: 6, height: 6)
                    Text(vm.drummerEnabled ? (isCompactWidth ? "ON" : "DRUMMER ON") : (isCompactWidth ? "OFF" : "DRUMMER OFF"))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(0.6)
                        .foregroundColor(vm.drummerEnabled ? DrumXYTheme.textPrimary : DrumXYTheme.textMuted)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(vm.drummerEnabled ? DrumXYTheme.purpleTint : DrumXYTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                        .stroke(vm.drummerEnabled ? DrumXYTheme.purple : DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerSmall)
            }
            .buttonStyle(.plain)

            // Requirement 9: 4-bar / 8-bar MIDI Drag-to-DAW directly at top of app
            HStack(spacing: 3) {
                HStack(spacing: 1) {
                    barToggleButton(4)
                    barToggleButton(8)
                }
                .padding(2)
                .background(DrumXYTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                        .stroke(DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerSmall)

                MIDIDragHandle(label: isCompactWidth ? "MIDI" : "DRAG MIDI", accent: true) {
                    vm.currentExportMIDIData()
                }
                .fixedSize()
            }

            Spacer(minLength: 4)

            // Page navigation tabs
            HStack(spacing: 2) {
                ForEach(DrumXYPage.allCases) { page in
                    let selected = (vm.activePage == page)
                    Button {
                        vm.activePage = page
                    } label: {
                        HStack(spacing: 4) {
                            Text(tabTitle(page))
                                .font(.system(size: 10, weight: selected ? .bold : .medium, design: .monospaced))
                                .tracking(0.5)
                                .foregroundColor(selected ? DrumXYTheme.textPrimary : DrumXYTheme.textSecondary)
                            if page == .song && vm.song.isEnabled {
                                Circle()
                                    .fill(DrumXYTheme.purpleBright)
                                    .frame(width: 5, height: 5)
                            }
                        }
                        .padding(.horizontal, isCompactWidth ? 6 : 9)
                        .padding(.vertical, 6)
                        .background(selected ? DrumXYTheme.purpleTint : Color.clear)
                        .overlay(
                            RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                .stroke(selected ? DrumXYTheme.purple : Color.clear, lineWidth: 1)
                        )
                        .cornerRadius(DrumXYTheme.cornerSmall)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(DrumXYTheme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                    .stroke(DrumXYTheme.hairline, lineWidth: 1)
            )
            .cornerRadius(DrumXYTheme.cornerSmall)

            // Presets shortcut in compact mode
            if isCompactWidth {
                Button {
                    vm.showPresetSheet = true
                } label: {
                    Image(systemName: "folder")
                        .font(.system(size: 11, weight: .semibold))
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
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(DrumXYTheme.background)
        .overlay(
            Rectangle()
                .fill(DrumXYTheme.hairline)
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
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(active ? DrumXYTheme.textPrimary : DrumXYTheme.textMuted)
                .padding(.horizontal, 5)
                .padding(.vertical, 4)
                .background(active ? DrumXYTheme.purple : Color.clear)
                .cornerRadius(3)
        }
        .buttonStyle(.plain)
    }

    private func tabTitle(_ page: DrumXYPage) -> String {
        if isCompactWidth {
            switch page {
            case .drummer: return "DRM"
            case .sequencer: return "SEQ"
            case .kitMap: return "KIT"
            case .song: return "SONG"
            }
        }
        switch page {
        case .drummer: return "DRUMMER"
        case .sequencer: return "SEQUENCER"
        case .kitMap: return "KIT MAP"
        case .song: return "SONG"
        }
    }
}
