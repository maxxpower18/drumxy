import SwiftUI

/// Song Mode arranger page with Smart Section Transition Logic (Requirement 13).
/// Smart Chorus fills & energy-aware transitions ONLY operate when Song Mode is enabled.
public struct SongModeView: View {
    @ObservedObject public var vm: DrumXYViewModel

    public init(vm: DrumXYViewModel) {
        self.vm = vm
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Top Song Mode Control Bar
            songHeaderBar

            // Quick-Add Bar from the 20 Pattern Slots
            quickAddSlotStrip

            // Arranged Song Timeline List
            if vm.song.blocks.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Text("NO SONG BLOCKS ARRANGED")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(DrumXYTheme.textSecondary)
                    Text("Tap any of your 20 slots above to build a song arrangement.")
                        .font(.system(size: 11))
                        .foregroundColor(DrumXYTheme.textMuted)
                    Spacer()
                }
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(spacing: 6) {
                        let startBars = computeBlockStartBars()
                        ForEach(Array(vm.song.blocks.enumerated()), id: \.element.id) { idx, block in
                            songBlockRow(index: idx, block: block, startBar: startBars[idx])

                            if idx + 1 < vm.song.blocks.count {
                                transitionIndicator(from: block, to: vm.song.blocks[idx + 1])
                            }
                        }
                    }
                    .padding(10)
                }
            }
        }
        .background(DrumXYTheme.background)
    }

    // MARK: - Top Song Mode Control Bar
    private var songHeaderBar: some View {
        HStack(spacing: 8) {
            // Enable / Disable Song Mode
            Button {
                vm.setSongModeEnabled(!vm.song.isEnabled)
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(vm.song.isEnabled ? DrumXYTheme.purpleBright : DrumXYTheme.textMuted)
                        .frame(width: 7, height: 7)
                    Text(vm.song.isEnabled ? "SONG MODE: ON" : "SONG MODE: OFF")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(vm.song.isEnabled ? .white : DrumXYTheme.textSecondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(vm.song.isEnabled ? DrumXYTheme.purple : DrumXYTheme.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                        .stroke(vm.song.isEnabled ? DrumXYTheme.purpleBright : DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerSmall)
            }
            .buttonStyle(.plain)

            // Smart Chorus/Transition Fill Logic toggle
            Button {
                vm.toggleSongSmartTransitions()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 10, weight: .semibold))
                    Text(vm.song.smartTransitions ? "SMART FILLS: ON" : "SMART FILLS: OFF")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                }
                .foregroundColor(vm.song.smartTransitions ? DrumXYTheme.purpleBright : DrumXYTheme.textMuted)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(vm.song.smartTransitions ? DrumXYTheme.purpleTint : DrumXYTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                        .stroke(vm.song.smartTransitions ? DrumXYTheme.purple : DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerSmall)
            }
            .buttonStyle(.plain)

            Button {
                vm.toggleSongLoop()
            } label: {
                Text(vm.song.loopSong ? "LOOP: ON" : "LOOP: OFF")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(vm.song.loopSong ? DrumXYTheme.textPrimary : DrumXYTheme.textMuted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(DrumXYTheme.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                            .stroke(DrumXYTheme.hairline, lineWidth: 1)
                    )
                    .cornerRadius(DrumXYTheme.cornerSmall)
            }
            .buttonStyle(.plain)

            Spacer()

            Text("\(vm.song.totalBars) BARS TOTAL")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(DrumXYTheme.textSecondary)

            MIDIDragHandle(label: "DRAG SONG MIDI", accent: true) {
                vm.currentSongMIDIData()
            }
            .fixedSize()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(DrumXYTheme.surfaceSubtle)
        .overlay(
            Rectangle().fill(DrumXYTheme.hairline).frame(height: 1),
            alignment: .bottom
        )
    }

    // MARK: - Quick-Add Bar for the 20 Slots
    private var quickAddSlotStrip: some View {
        HStack(spacing: 6) {
            Text("+ ADD SLOT")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(DrumXYTheme.purpleBright)
                .padding(.leading, 10)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(vm.slots) { slot in
                        Button {
                            vm.addSongBlock(slotIndex: slot.index, bars: 4)
                        } label: {
                            HStack(spacing: 3) {
                                Text(String(format: "%02d", slot.index + 1))
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(DrumXYTheme.purpleBright)
                                Text(slot.name)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(DrumXYTheme.textPrimary)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 5)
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
                .padding(.vertical, 6)
            }
        }
        .background(DrumXYTheme.background)
        .overlay(
            Rectangle().fill(DrumXYTheme.hairline).frame(height: 1),
            alignment: .bottom
        )
    }

    // MARK: - Single Arranged Block Row
    private func songBlockRow(index: Int, block: SongBlock, startBar: Int) -> some View {
        let slot = vm.slots[max(0, min(vm.slots.count - 1, block.slotIndex))]
        let pat = PatternLibrary.shared.pattern(id: slot.patternId)
        let isPlayingBlock = (vm.activeSongBlockIndex == index && vm.isPlaying && vm.song.isEnabled)
        let endBar = startBar + block.bars - 1

        return HStack(spacing: 10) {
            // Bar Range Badge
            VStack(alignment: .leading, spacing: 2) {
                Text("BAR \(startBar)–\(endBar)")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(isPlayingBlock ? DrumXYTheme.purpleBright : DrumXYTheme.textSecondary)
                Text(String(format: "SLOT %02d", slot.index + 1))
                    .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                    .foregroundColor(DrumXYTheme.textMuted)
            }
            .frame(width: 72, alignment: .leading)

            // Slot & Pattern Info (tap to jump/edit that slot)
            Button {
                vm.selectSlot(slot.index)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(slot.name)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(DrumXYTheme.textPrimary)
                    Text("\(slot.genre.rawValue) · \(pat.name)")
                        .font(.system(size: 10))
                        .foregroundColor(DrumXYTheme.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            // Progressive Build / Crescendo toggle for this Song Block
            Button {
                var updated = block
                updated.crescendo.toggle()
                vm.updateSongBlock(updated)
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 8.5, weight: .bold))
                    Text("BUILD")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                }
                .foregroundColor(block.crescendo ? .white : DrumXYTheme.textMuted)
                .padding(.horizontal, 7)
                .padding(.vertical, 5)
                .background(block.crescendo ? DrumXYTheme.purple : DrumXYTheme.background)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                        .stroke(block.crescendo ? DrumXYTheme.purpleBright : DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerSmall)
            }
            .buttonStyle(.plain)

            // Section Role Picker (drives Smart Song Transition Logic!)
            Menu {
                ForEach(SongSectionRole.allCases) { role in
                    Button(role.rawValue) {
                        var updated = block
                        updated.sectionRole = role
                        vm.updateSongBlock(updated)
                    }
                }
            } label: {
                Text(block.sectionRole.rawValue.uppercased())
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(block.sectionRole == .chorus || block.sectionRole == .solo ? DrumXYTheme.purpleBright : DrumXYTheme.textPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(block.sectionRole == .chorus ? DrumXYTheme.purpleTint : DrumXYTheme.background)
                    .overlay(
                        RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                            .stroke(block.sectionRole == .chorus ? DrumXYTheme.purple : DrumXYTheme.hairline, lineWidth: 1)
                    )
                    .cornerRadius(DrumXYTheme.cornerSmall)
            }

            // Bars length picker
            Menu {
                ForEach([1, 2, 4, 8, 12, 16], id: \.self) { count in
                    Button("\(count) Bars") {
                        var updated = block
                        updated.bars = count
                        vm.updateSongBlock(updated)
                    }
                }
            } label: {
                Text("\(block.bars) BARS")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(DrumXYTheme.textPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(DrumXYTheme.background)
                    .overlay(
                        RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                            .stroke(DrumXYTheme.hairline, lineWidth: 1)
                    )
                    .cornerRadius(DrumXYTheme.cornerSmall)
            }

            // Reorder / Duplicate / Delete buttons
            HStack(spacing: 4) {
                iconBtn("chevron.up") { vm.moveSongBlock(id: block.id, direction: -1) }
                iconBtn("chevron.down") { vm.moveSongBlock(id: block.id, direction: 1) }
                iconBtn("plus.square.on.square") { vm.duplicateSongBlock(id: block.id) }
                iconBtn("trash", tint: DrumXYTheme.danger) { vm.removeSongBlock(id: block.id) }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(isPlayingBlock ? DrumXYTheme.purpleTint : DrumXYTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: DrumXYTheme.cornerMedium)
                .stroke(isPlayingBlock ? DrumXYTheme.purpleBright : DrumXYTheme.hairline, lineWidth: 1)
        )
        .cornerRadius(DrumXYTheme.cornerMedium)
    }

    @ViewBuilder
    private func transitionIndicator(from current: SongBlock, to next: SongBlock) -> some View {
        let delta = next.sectionRole.energyTier - current.sectionRole.energyTier
        let active = vm.song.isEnabled
        let text: String = {
            switch current.transitionStyle {
            case .dropStop1Beat:
                return "DROP STOP · 1-BEAT SILENCE → CRASH DOWNBEAT"
            case .dropStop2Beats:
                return "DROP STOP · 2-BEAT SILENCE → CRASH DOWNBEAT"
            case .bigFill:
                return "BIG BUILD FILL → CRASH DOWNBEAT"
            case .turnaround:
                return "1-BEAT TURNAROUND FILL"
            case .direct:
                return "DIRECT TRANSITION"
            case .auto:
                if !vm.song.smartTransitions { return "AUTO · DIRECT (SMART OFF)" }
                if next.sectionRole == .chorus || next.sectionRole == .solo || delta >= 1 {
                    let big = (delta >= 2) || (current.sectionRole == .preChorus && next.sectionRole == .chorus)
                    return big ? "AUTO SMART · 4-BEAT CHORUS BUILD → CRASH" : "AUTO SMART · 2-BEAT CHORUS FILL → CRASH"
                }
                if delta <= -1 {
                    return "AUTO SMART · SOFT RESOLVING TURNAROUND"
                }
                return "AUTO SMART · PHRASE TURNAROUND"
            }
        }()

        HStack(spacing: 6) {
            Rectangle().fill(DrumXYTheme.hairline).frame(width: 24, height: 1)

            Menu {
                ForEach(SongTransitionStyle.allCases) { style in
                    Button {
                        var updated = current
                        updated.transitionStyle = style
                        vm.updateSongBlock(updated)
                    } label: {
                        HStack {
                            Text(style.rawValue)
                            if current.transitionStyle == style {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(text)
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .tracking(0.6)
                        .foregroundColor(active ? DrumXYTheme.purpleBright : DrumXYTheme.textMuted)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 7.5, weight: .bold))
                        .foregroundColor(DrumXYTheme.purpleBright.opacity(0.8))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(current.transitionStyle == .dropStop1Beat || current.transitionStyle == .dropStop2Beats ? DrumXYTheme.purpleTint : DrumXYTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(current.transitionStyle == .auto ? DrumXYTheme.hairline : DrumXYTheme.purple, lineWidth: 1)
                )
                .cornerRadius(3)
            }

            Rectangle().fill(DrumXYTheme.hairline).frame(height: 1)
        }
        .padding(.horizontal, 12)
    }

    private func iconBtn(_ systemName: String, tint: Color = DrumXYTheme.textSecondary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 24, height: 24)
                .background(DrumXYTheme.background)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(3)
        }
        .buttonStyle(.plain)
    }

    private func computeBlockStartBars() -> [Int] {
        var result: [Int] = []
        var bar = 1
        for block in vm.song.blocks {
            result.append(bar)
            bar += block.bars
        }
        return result
    }
}
