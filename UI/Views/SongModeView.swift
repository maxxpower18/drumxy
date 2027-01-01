import SwiftUI

/// Material 3 Dark Song Mode arranger with Smart Section Transition Logic & Build/Crescendo (Requirement 13).
/// Smart Chorus fills & energy-aware transitions ONLY operate when Song Mode is enabled.
public struct SongModeView: View {
    @ObservedObject public var vm: DrumXYViewModel

    public init(vm: DrumXYViewModel) {
        self.vm = vm
    }

    public var body: some View {
        VStack(spacing: 0) {
            songHeaderBar
            quickAddSlotStrip

            if vm.song.blocks.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Text("No song sections yet")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(DrumXYTheme.onSurface)
                    Text("Tap any of your 20 slots above to start building an arrangement.")
                        .font(.system(size: 12.5))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                    Spacer()
                }
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(spacing: 8) {
                        let startBars = computeBlockStartBars()
                        ForEach(Array(vm.song.blocks.enumerated()), id: \.element.id) { idx, block in
                            songBlockRow(index: idx, block: block, startBar: startBars[idx])

                            if idx + 1 < vm.song.blocks.count {
                                transitionIndicator(from: block, to: vm.song.blocks[idx + 1])
                            }
                        }
                    }
                    .padding(12)
                }
            }
        }
        .background(DrumXYTheme.background)
    }

    // MARK: - Top Song Mode Control Bar
    private var songHeaderBar: some View {
        HStack(spacing: 8) {
            Button {
                vm.setSongModeEnabled(!vm.song.isEnabled)
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(vm.song.isEnabled ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                        .frame(width: 7, height: 7)
                    Text(vm.song.isEnabled ? "Song Mode On" : "Song Mode Off")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(vm.song.isEnabled ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
                }
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(vm.song.isEnabled ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainer)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                vm.toggleSongSmartTransitions()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 11, weight: .semibold))
                    Text(vm.song.smartTransitions ? "Smart Fills" : "Smart Fills Off")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundColor(vm.song.smartTransitions ? DrumXYTheme.onSecondaryContainer : DrumXYTheme.onSurfaceMuted)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(vm.song.smartTransitions ? DrumXYTheme.secondaryContainer : DrumXYTheme.surfaceContainer)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                vm.toggleSongLoop()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "repeat")
                        .font(.system(size: 11, weight: .semibold))
                    Text(vm.song.loopSong ? "Loop On" : "Loop Off")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundColor(vm.song.loopSong ? DrumXYTheme.onSecondaryContainer : DrumXYTheme.onSurfaceMuted)
                .padding(.horizontal, 11)
                .frame(height: 32)
                .background(vm.song.loopSong ? DrumXYTheme.secondaryContainer : DrumXYTheme.surfaceContainer)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            Text("\(vm.song.totalBars) bars")
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundColor(DrumXYTheme.onSurfaceVariant)

            MIDIDragHandle(label: "Drag Song MIDI", accent: true) {
                vm.currentSongMIDIData()
            }
            .fixedSize()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(DrumXYTheme.surfaceBar)
        .overlay(
            Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1),
            alignment: .bottom
        )
    }

    // MARK: - Quick-Add Bar for the 20 Slots
    private var quickAddSlotStrip: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .bold))
                Text("Add")
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .foregroundColor(DrumXYTheme.primary)
            .padding(.leading, 12)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(vm.slots) { slot in
                        Button {
                            vm.addSongBlock(slotIndex: slot.index, bars: 4)
                        } label: {
                            HStack(spacing: 5) {
                                Text("\(slot.index + 1)")
                                    .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                                    .foregroundColor(DrumXYTheme.primary)
                                Text(slot.name)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(DrumXYTheme.onSurface)
                            }
                            .padding(.horizontal, 11)
                            .frame(height: 28)
                            .background(DrumXYTheme.surfaceContainer)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 7)
            }
        }
        .background(DrumXYTheme.background)
        .overlay(
            Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1),
            alignment: .bottom
        )
    }

    // MARK: - Single Arranged Block Card (Borderless Material 3 Surface)
    private func songBlockRow(index: Int, block: SongBlock, startBar: Int) -> some View {
        let slot = vm.slots[max(0, min(vm.slots.count - 1, block.slotIndex))]
        let pat = PatternLibrary.shared.pattern(id: slot.patternId)
        let isPlayingBlock = (vm.activeSongBlockIndex == index && vm.isPlaying && vm.song.isEnabled)
        let endBar = startBar + block.bars - 1

        return HStack(spacing: 12) {
            // Bar Range column
            VStack(alignment: .leading, spacing: 2) {
                Text("Bar \(startBar)–\(endBar)")
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundColor(isPlayingBlock ? DrumXYTheme.primary : DrumXYTheme.onSurface)
                Text("Slot \(slot.index + 1)")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundColor(DrumXYTheme.onSurfaceMuted)
            }
            .frame(width: 78, alignment: .leading)

            // Slot & Pattern Info
            Button {
                vm.selectSlot(slot.index)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(slot.name)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(DrumXYTheme.onSurface)
                    Text("\(slot.genre.rawValue) · \(pat.name)")
                        .font(.system(size: 11.5))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            // Progressive Build / Crescendo chip
            Button {
                var updated = block
                updated.crescendo.toggle()
                vm.updateSongBlock(updated)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Build")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundColor(block.crescendo ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceMuted)
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(block.crescendo ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainerHigh)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            // Section Role Picker (instant 1-tap Material 3 menu)
            M3MenuTrigger(
                title: "Section Role",
                options: {
                    SongSectionRole.allCases.map { role in
                        M3MenuOption(title: role.rawValue, isSelected: block.sectionRole == role) {
                            var updated = block
                            updated.sectionRole = role
                            vm.updateSongBlock(updated)
                        }
                    }
                }
            ) {
                let highEnergy = (block.sectionRole == .chorus || block.sectionRole == .solo)
                HStack(spacing: 4) {
                    Text(block.sectionRole.rawValue)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(highEnergy ? DrumXYTheme.onSecondaryContainer : DrumXYTheme.onSurface)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundColor(highEnergy ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                }
                .padding(.horizontal, 11)
                .frame(height: 30)
                .background(highEnergy ? DrumXYTheme.secondaryContainer : DrumXYTheme.surfaceContainerHigh)
                .clipShape(Capsule())
            }

            // Bars length picker
            M3MenuTrigger(
                title: "Section Length",
                options: {
                    [1, 2, 4, 8, 12, 16].map { count in
                        M3MenuOption(id: "bars_\(count)", title: "\(count) Bars", isSelected: block.bars == count) {
                            var updated = block
                            updated.bars = count
                            vm.updateSongBlock(updated)
                        }
                    }
                }
            ) {
                HStack(spacing: 4) {
                    Text("\(block.bars) bars")
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundColor(DrumXYTheme.onSurface)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundColor(DrumXYTheme.onSurfaceMuted)
                }
                .padding(.horizontal, 11)
                .frame(height: 30)
                .background(DrumXYTheme.surfaceContainerHigh)
                .clipShape(Capsule())
            }

            // Clean circular tonal action icons
            HStack(spacing: 5) {
                iconBtn("chevron.up") { vm.moveSongBlock(id: block.id, direction: -1) }
                iconBtn("chevron.down") { vm.moveSongBlock(id: block.id, direction: 1) }
                iconBtn("plus.square.on.square") { vm.duplicateSongBlock(id: block.id) }
                iconBtn("trash", tint: DrumXYTheme.error) { vm.removeSongBlock(id: block.id) }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(isPlayingBlock ? DrumXYTheme.secondaryContainer : DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    @ViewBuilder
    private func transitionIndicator(from current: SongBlock, to next: SongBlock) -> some View {
        let delta = next.sectionRole.energyTier - current.sectionRole.energyTier
        let active = vm.song.isEnabled
        let isDrop = (current.transitionStyle == .dropStop1Beat || current.transitionStyle == .dropStop2Beats)
        let text: String = {
            switch current.transitionStyle {
            case .dropStop1Beat:
                return "1-Beat Drop Stop → Crash"
            case .dropStop2Beats:
                return "2-Beat Drop Stop → Crash"
            case .bigFill:
                return "Big Build Fill → Crash"
            case .turnaround:
                return "1-Beat Turnaround"
            case .direct:
                return "Direct Transition"
            case .auto:
                if !vm.song.smartTransitions { return "Auto · Direct (Smart Off)" }
                if next.sectionRole == .chorus || next.sectionRole == .solo || delta >= 1 {
                    let big = (delta >= 2) || (current.sectionRole == .preChorus && next.sectionRole == .chorus)
                    return big ? "Smart · 4-Beat Chorus Build → Crash" : "Smart · 2-Beat Chorus Fill → Crash"
                }
                if delta <= -1 {
                    return "Smart · Soft Turnaround"
                }
                return "Smart · Phrase Turnaround"
            }
        }()

        HStack(spacing: 8) {
            Rectangle().fill(DrumXYTheme.outlineVariant).frame(width: 28, height: 1)

            M3MenuTrigger(
                title: "Transition Style",
                options: {
                    SongTransitionStyle.allCases.map { style in
                        M3MenuOption(title: style.rawValue, isSelected: current.transitionStyle == style) {
                            var updated = current
                            updated.transitionStyle = style
                            vm.updateSongBlock(updated)
                        }
                    }
                }
            ) {
                HStack(spacing: 5) {
                    Text(text)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(active ? (isDrop ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.primary) : DrumXYTheme.onSurfaceMuted)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundColor(active ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                }
                .padding(.horizontal, 11)
                .frame(height: 24)
                .background(isDrop ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainer)
                .clipShape(Capsule())
            }

            Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1)
        }
        .padding(.horizontal, 12)
    }

    private func iconBtn(_ systemName: String, tint: Color = DrumXYTheme.onSurfaceVariant, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(tint)
                .frame(width: 28, height: 28)
                .background(DrumXYTheme.surfaceContainerHigh)
                .clipShape(Circle())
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
