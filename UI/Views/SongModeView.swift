import SwiftUI

/// Material 3 Dark Song Mode arranger with Smart Section Transition Logic, Build/Crescendo,
/// full per-block Crash control, and dedicated beat-accurate Suspense Break / Pickup Fill blocks.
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
                    Text("Tap + Break / Fill or any of your 20 slots above to build an arrangement.")
                        .font(.system(size: 12.5))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                    Spacer()
                }
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(spacing: 8) {
                        let beatStarts = computeBlockStartBeats()
                        ForEach(Array(vm.song.blocks.enumerated()), id: \.element.id) { idx, block in
                            if block.kind == .breakFill {
                                breakFillBlockRow(index: idx, block: block, startBeat: beatStarts[idx])
                            } else {
                                songBlockRow(index: idx, block: block, startBeat: beatStarts[idx])
                            }

                            if idx + 1 < vm.song.blocks.count {
                                transitionIndicator(index: idx, from: block, to: vm.song.blocks[idx + 1])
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

            Text(vm.song.formattedDurationLabel)
                .font(.system(size: 12, weight: .semibold).monospacedDigit())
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

    // MARK: - Quick-Add Bar (+ Break / Fill + All 20 Slots)
    private var quickAddSlotStrip: some View {
        HStack(spacing: 8) {
            // Dedicated 1-tap + Break / Fill button
            Button {
                vm.addSongBreakBlock()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "pause.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                    Text("+ Break / Fill")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundColor(DrumXYTheme.onPrimaryContainer)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(DrumXYTheme.primaryContainer)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.leading, 12)

            Rectangle()
                .fill(DrumXYTheme.outlineVariant)
                .frame(width: 1, height: 18)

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

    // MARK: - Dedicated Suspense Break / Pickup Fill Block Card
    private func breakFillBlockRow(index: Int, block: SongBlock, startBeat: Double) -> some View {
        let isPlayingBlock = (vm.activeSongBlockIndex == index && vm.isPlaying && vm.song.isEnabled)
        let fillStyles: [FillCharacterOverride] = [.auto, .snare, .tomCascade, .linearKS, .buildRoll]

        let summaryText: String = {
            let startLabel = (block.breakEntry == .stopHit) ? "Stop Hit" : "Silence"
            if block.breakPickupFill == .none {
                return "\(startLabel) · Full rest"
            }
            return "\(startLabel) → \(block.breakPickupFill.label) (\(block.breakFillStyle.rawValue))"
        }()

        return HStack(spacing: 10) {
            // Exact timeline position badge
            VStack(alignment: .leading, spacing: 2) {
                Text(formatBeatRange(startBeat: startBeat, durationBeats: block.durationBeats))
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .foregroundColor(isPlayingBlock ? DrumXYTheme.primary : DrumXYTheme.onPrimaryContainer)
                Text("Break")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(DrumXYTheme.primary)
            }
            .frame(width: 82, alignment: .leading)

            // Break Title & Live Summary
            HStack(spacing: 8) {
                Image(systemName: "pause.circle.fill")
                    .font(.system(size: 16))
                    .foregroundColor(DrumXYTheme.primary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Suspense Break / Fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(DrumXYTheme.onSurface)
                    Text(summaryText)
                        .font(.system(size: 11))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Length picker (1 Beat, 2 Beats, 1 Bar, 2 Bars)
            M3MenuTrigger(
                title: "Break Length",
                options: {
                    BreakDuration.allCases.map { dur in
                        M3MenuOption(id: "bd_\(dur.rawValue)", title: dur.label, isSelected: block.breakDuration == dur) {
                            var updated = block
                            updated.breakDuration = dur
                            vm.updateSongBlock(updated)
                        }
                    }
                }
            ) {
                compactDropdownPill(block.breakDuration.label, highlighted: false)
            }

            // Entry Hit picker (Silence vs Beat-1 Stop Hit)
            M3MenuTrigger(
                title: "Break Entry",
                options: {
                    BreakEntryHit.allCases.map { entry in
                        M3MenuOption(title: entry.rawValue, isSelected: block.breakEntry == entry) {
                            var updated = block
                            updated.breakEntry = entry
                            vm.updateSongBlock(updated)
                        }
                    }
                }
            ) {
                compactDropdownPill(block.breakEntry.rawValue, highlighted: block.breakEntry == .stopHit)
            }

            // Pickup Fill picker (None, Last 1 Beat, Last 2 Beats, Last 3 Beats, Full Bar Fill)
            M3MenuTrigger(
                title: "Pickup Fill",
                options: {
                    BreakPickupFill.allCases.map { pickup in
                        M3MenuOption(id: "pf_\(pickup.rawValue)", title: pickup.label, isSelected: block.breakPickupFill == pickup) {
                            var updated = block
                            updated.breakPickupFill = pickup
                            vm.updateSongBlock(updated)
                        }
                    }
                }
            ) {
                compactDropdownPill(block.breakPickupFill.label, highlighted: block.breakPickupFill != .none)
            }

            // Fill Style picker (when pickup fill is active)
            if block.breakPickupFill != .none {
                M3MenuTrigger(
                    title: "Fill Style",
                    options: {
                        fillStyles.map { st in
                            M3MenuOption(title: st.rawValue, isSelected: block.breakFillStyle == st) {
                                var updated = block
                                updated.breakFillStyle = st
                                vm.updateSongBlock(updated)
                            }
                        }
                    }
                ) {
                    compactDropdownPill("Fill: \(block.breakFillStyle.rawValue)", highlighted: block.breakFillStyle != .auto)
                }
            }

            // Reorder / Duplicate / Delete icons
            HStack(spacing: 5) {
                iconBtn("chevron.up") { vm.moveSongBlock(id: block.id, direction: -1) }
                iconBtn("chevron.down") { vm.moveSongBlock(id: block.id, direction: 1) }
                iconBtn("plus.square.on.square") { vm.duplicateSongBlock(id: block.id) }
                iconBtn("trash", tint: DrumXYTheme.error) { vm.removeSongBlock(id: block.id) }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(isPlayingBlock ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainer)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    // MARK: - Single Arranged Pattern Block Card (with Full Per-Block Crash Control)
    private func songBlockRow(index: Int, block: SongBlock, startBeat: Double) -> some View {
        let slot = vm.slots[max(0, min(vm.slots.count - 1, block.slotIndex))]
        let pat = PatternLibrary.shared.pattern(id: slot.patternId)
        let isPlayingBlock = (vm.activeSongBlockIndex == index && vm.isPlaying && vm.song.isEnabled)

        return HStack(spacing: 10) {
            // Bar Range column
            VStack(alignment: .leading, spacing: 2) {
                Text(formatBeatRange(startBeat: startBeat, durationBeats: block.durationBeats))
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .foregroundColor(isPlayingBlock ? DrumXYTheme.primary : DrumXYTheme.onSurface)
                Text("Slot \(slot.index + 1)")
                    .font(.system(size: 10.5).monospacedDigit())
                    .foregroundColor(DrumXYTheme.onSurfaceMuted)
            }
            .frame(width: 82, alignment: .leading)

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

            // v1.8.0 Full Per-Block Crash Control (Auto / Beat 1 / 4 Bars / 2 Bars / Off)
            M3MenuTrigger(
                title: "Block Crash",
                options: {
                    SongBlockCrashMode.allCases.map { mode in
                        M3MenuOption(title: crashMenuLabel(mode), isSelected: block.crashMode == mode) {
                            var updated = block
                            updated.crashMode = mode
                            vm.updateSongBlock(updated)
                        }
                    }
                }
            ) {
                compactDropdownPill("Crash: \(block.crashMode.rawValue)", highlighted: block.crashMode != .auto)
            }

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
                .padding(.horizontal, 10)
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
                compactDropdownPill("\(block.bars) bars", highlighted: false)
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
    private func transitionIndicator(index: Int, from current: SongBlock, to next: SongBlock) -> some View {
        let delta = next.sectionRole.energyTier - current.sectionRole.energyTier
        let active = vm.song.isEnabled
        let isDrop = (current.transitionStyle == .dropStop1Beat || current.transitionStyle == .dropStop2Beats)
        let text: String = {
            if current.kind == .breakFill {
                return current.breakPickupFill == .none
                    ? "Break Rest → Downbeat Crash"
                    : "Break Pickup Fill → Downbeat Crash"
            }
            if next.kind == .breakFill {
                return "Clean Cut into Suspense Break"
            }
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
            Rectangle().fill(DrumXYTheme.outlineVariant).frame(width: 24, height: 1)

            if current.kind == .pattern && next.kind == .pattern {
                M3MenuTrigger(
                    title: "Transition Style",
                    options: {
                        SongTransitionStyle.allCases.map { style in
                            M3MenuOption(title: style.rawValue, isSelected: current.transitionStyle == style) {
                                var updated = current
                                updated.transitionStyle = style
                                vm.updateSongBlock(updated)
                            }
                        } + [
                            M3MenuOption(id: "insert_break_\(index)", title: "+ Insert Suspense Break / Fill Here", subtitle: "Silence + pickup fill into next section", isSelected: false) {
                                vm.addSongBreakBlock(afterIndex: index, duration: .oneBar, entry: .silence, pickupFill: .last2Beats)
                            }
                        ]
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
            } else {
                Text(text)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(active ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                    .padding(.horizontal, 10)
                    .frame(height: 22)
                    .background(DrumXYTheme.surfaceContainer)
                    .clipShape(Capsule())
            }

            Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1)
        }
        .padding(.horizontal, 12)
    }

    private func compactDropdownPill(_ title: String, highlighted: Bool) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                .foregroundColor(highlighted ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurface)
                .lineLimit(1)
            Image(systemName: "chevron.down")
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundColor(highlighted ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
        }
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(highlighted ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainerHigh)
        .clipShape(Capsule())
    }

    private func crashMenuLabel(_ mode: SongBlockCrashMode) -> String {
        switch mode {
        case .auto: return "Auto (Smart / Slot)"
        case .beat1: return "Beat 1 Downbeat"
        case .every4Bars: return "Every 4 Bars"
        case .every2Bars: return "Every 2 Bars"
        case .off: return "Off (No Crash)"
        }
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

    private func computeBlockStartBeats() -> [Double] {
        var result: [Double] = []
        var beat = 0.0
        for block in vm.song.blocks {
            result.append(beat)
            beat += block.durationBeats
        }
        return result
    }

    private func formatBeatRange(startBeat: Double, durationBeats: Double) -> String {
        let sBeat = Int(startBeat.rounded())
        let dur = Int(durationBeats.rounded())
        let startBar = (sBeat / 4) + 1
        let startBeatInBar = (sBeat % 4) + 1

        if startBeatInBar == 1 && dur % 4 == 0 {
            let bars = dur / 4
            if bars == 1 { return "Bar \(startBar)" }
            return "Bar \(startBar)–\(startBar + bars - 1)"
        }
        if startBeatInBar == 1 {
            return "Bar \(startBar) · \(dur)b"
        }
        return "B\(startBar).\(startBeatInBar) · \(dur)b"
    }
}
