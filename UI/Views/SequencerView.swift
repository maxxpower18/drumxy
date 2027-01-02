import SwiftUI

/// Material 3 Dark full 4-bar (64-step) or 8-bar (128-step) visual Sequencer
/// with direct Kick & Snare ONLY drawing (Requirement 4) and synced Lock K/S state.
/// Shows ONE clean 4-bar grid at a time; in 8-bar mode provides 2 crisp buttons:
/// [Bars 1–4] and [Bars 5–8].
public struct SequencerView: View {
    @ObservedObject public var vm: DrumXYViewModel
    @State private var brushLevel: Int = 3 // 3=Loud, 2=Normal, 1=Ghost, 0=Erase
    @State private var showingSecondHalf: Bool = false // false = Bars 1–4 (0..<64), true = Bars 5–8 (64..<128)

    public init(vm: DrumXYViewModel) {
        self.vm = vm
    }

    private var totalBars: Int {
        vm.previewGrid.barCount
    }

    private var visibleStepRange: Range<Int> {
        let total = vm.previewGrid.stepCount
        if totalBars == 8 && showingSecondHalf && total >= 128 {
            return 64..<128
        }
        return 0..<min(64, total)
    }

    private var lanes: [(DrumPartGroup, String, Bool)] {
        var base: [(DrumPartGroup, String, Bool)] = [
            (.crash,     "Crash",     false),
            (.ride,      "Ride",      false),
            (.hatOpen,   "Open HH",   false),
            (.hatClosed, "Closed HH", false),
            (.hatPedal,  "Pedal HH",  false),
            (.toms,      "Toms",      false),
            (.snare,     "Snare",     true),
            (.kick,      "Kick",      true)
        ]
        let isPercGenre = (vm.activeSlot.genre == .percussion)
        for customPart in DrumPartID.customParts {
            let cfg = vm.kitMap.config(for: customPart)
            if cfg.enabled && (cfg.customGroove != .off || (isPercGenre && cfg.smartPercussionRole != nil)) {
                base.insert((customPart.group, cfg.displayName, false), at: 0)
            }
        }
        return base
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 12) {
                // Header toolbar card
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(vm.activeSlot.name) · \(vm.currentPattern.name)")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(DrumXYTheme.onSurface)
                            Text("Tap or drag in Kick & Snare to draw. Other lanes follow the drummer.")
                                .font(.system(size: 11.5))
                                .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        }

                        Spacer()

                        // 4-Bar / 8-Bar length pill toggle
                        HStack(spacing: 2) {
                            barLengthPill(4)
                            barLengthPill(8)
                        }
                        .padding(3)
                        .background(DrumXYTheme.surfaceContainerHigh)
                        .clipShape(Capsule())

                        // Synced Lock K/S Groove Hybridizer toggle
                        let ksLocked = vm.activeSlot.kickSnareLocked
                        Button {
                            vm.toggleKickSnareHybridLock()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: ksLocked ? "lock.fill" : "lock.open")
                                    .font(.system(size: 11, weight: .semibold))
                                Text(ksLocked ? "K/S Locked" : "Lock K/S")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundColor(ksLocked ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurface)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(ksLocked ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainerHigh)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        // Regenerate hats/ghosts while keeping custom Kick/Snare locked
                        Button {
                            vm.regeneratePatternVariant()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 11, weight: .semibold))
                                Text("Regenerate")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundColor(DrumXYTheme.onPrimary)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(DrumXYTheme.primary)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    // Second row: Draw Brush Selector + Clean 2-Button First 4 / Last 4 Bars Switcher + Custom K/S Actions
                    HStack(spacing: 10) {
                        HStack(spacing: 2) {
                            Text("Draw")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(DrumXYTheme.onSurfaceMuted)
                                .padding(.horizontal, 8)
                            brushPill("Loud", level: 3)
                            brushPill("Normal", level: 2)
                            brushPill("Ghost", level: 1)
                            brushPill("Erase", level: 0)
                        }
                        .padding(3)
                        .background(DrumXYTheme.surfaceContainerHigh)
                        .clipShape(Capsule())

                        // Exact 2-button First 4 Bars / Last 4 Bars switcher when in 8-bar mode
                        if totalBars == 8 {
                            HStack(spacing: 3) {
                                halfPageButton("Bars 1–4", secondHalf: false)
                                halfPageButton("Bars 5–8", secondHalf: true)
                            }
                            .padding(3)
                            .background(DrumXYTheme.surfaceContainerHigh)
                            .clipShape(Capsule())
                        }

                        Spacer()

                        if vm.activeSlot.customKS.kickEnabled || vm.activeSlot.customKS.snareEnabled {
                            Button {
                                vm.tileFirstTwoBarsCustomKickSnare()
                            } label: {
                                Text("Repeat 1–2")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(DrumXYTheme.onSecondaryContainer)
                                    .padding(.horizontal, 12)
                                    .frame(height: 30)
                                    .background(DrumXYTheme.secondaryContainer)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)

                            Button {
                                vm.clearCustomKickSnare()
                            } label: {
                                Text("Follow Drummer")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(DrumXYTheme.onSurfaceVariant)
                                    .padding(.horizontal, 12)
                                    .frame(height: 30)
                                    .background(DrumXYTheme.surfaceContainerHigh)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(14)
                .background(DrumXYTheme.surfaceContainerLow)
                .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))

                // Single Clean Full-Width 4-Bar Matrix Card (Bars 1–4 or Bars 5–8)
                sequencerMatrixCard(range: visibleStepRange)

                // Quiet Legend footer
                HStack(spacing: 16) {
                    legendDot(color: DrumXYTheme.primary, text: "Editable Kick & Snare")
                    legendDot(color: DrumXYTheme.accentViolet, text: "Drummer Auto")
                    legendDot(color: DrumXYTheme.primaryContainer, text: vm.activeSlot.fillType == .silentStop ? "Stop Zone" : "Fill Zone")
                    Spacer()
                    Text(totalBars == 8 ? (showingSecondHalf ? "Showing Bars 5–8 of 8" : "Showing Bars 1–4 of 8") : "Showing Bars 1–4")
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                }
                .padding(.horizontal, 6)
            }
            .padding(12)
        }
        .background(DrumXYTheme.background)
        .onChange(of: vm.exportBarCount) { _, newBars in
            if newBars == 4 {
                showingSecondHalf = false
            }
        }
    }

    private func halfPageButton(_ title: String, secondHalf: Bool) -> some View {
        let active = (showingSecondHalf == secondHalf)
        let targetRange = secondHalf ? 64..<128 : 0..<64
        let playheadHere = vm.isPlaying && targetRange.contains(vm.currentStep)

        return Button {
            showingSecondHalf = secondHalf
        } label: {
            HStack(spacing: 5) {
                if playheadHere {
                    Circle()
                        .fill(active ? DrumXYTheme.primary : DrumXYTheme.accentViolet)
                        .frame(width: 6, height: 6)
                }
                Text(title)
                    .font(.system(size: 12, weight: active ? .semibold : .medium).monospacedDigit())
                    .foregroundColor(active ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
            }
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(active ? DrumXYTheme.primaryContainer : Color.clear)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Single Full-Width 4-Bar Matrix Card
    private func sequencerMatrixCard(range: Range<Int>) -> some View {
        HStack(alignment: .top, spacing: 10) {
            // Fixed Left Column: Part labels + mute + Custom/Auto indicator
            VStack(spacing: 6) {
                Text("Part")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(DrumXYTheme.onSurfaceMuted)
                    .frame(height: 20, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1)

                ForEach(lanes, id: \.0) { group, label, editable in
                    laneHeaderCell(group: group, label: label, editable: editable)
                }
            }
            .frame(width: 96)

            // Right Grid: 64 steps cleanly fitting the full width (4 full bars)
            VStack(spacing: 6) {
                // Bar & Fill Ruler
                HStack(spacing: 1.5) {
                    ForEach(range, id: \.self) { step in
                        let isPlayhead = vm.isPlaying && (vm.currentStep == step)
                        let isFill = vm.previewGrid.fillStepIndices.contains(step)
                        let isFillStart = isFill && !vm.previewGrid.fillStepIndices.contains(step - 1)
                        let barNum = (step / 16) + 1
                        let isBarStart = (step % 16 == 0)
                        let label: String = {
                            if isFillStart { return vm.activeSlot.fillType == .silentStop ? "S" : "F" }
                            if isBarStart { return "B\(barNum)" }
                            return ""
                        }()
                        Text(label)
                            .font(.system(size: 10, weight: .semibold).monospacedDigit())
                            .foregroundColor(isPlayhead ? DrumXYTheme.onPrimary : (isFill ? DrumXYTheme.primary : (isBarStart ? DrumXYTheme.onSurface : DrumXYTheme.onSurfaceMuted)))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 2)
                            .background(isPlayhead ? DrumXYTheme.primary : (isFill ? DrumXYTheme.primaryContainer : Color.clear))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                }
                .frame(height: 20)

                Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1)

                // Step rows
                ForEach(lanes, id: \.0) { group, _, editable in
                    stepRowGrid(group: group, editable: editable, range: range)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(14)
        .background(DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    private func laneHeaderCell(group: DrumPartGroup, label: String, editable: Bool) -> some View {
        let muted = vm.activeSlot.mutedGroups.contains(group)
        let isCustomLocked: Bool = (group == .kick && vm.activeSlot.customKS.kickEnabled)
            || (group == .snare && vm.activeSlot.customKS.snareEnabled)

        return HStack(spacing: 7) {
            Button {
                vm.togglePartGroupMute(group)
            } label: {
                Circle()
                    .fill(muted ? DrumXYTheme.onSurfaceMuted.opacity(0.35) : (editable ? DrumXYTheme.primary : DrumXYTheme.accentViolet))
                    .frame(width: 8, height: 8)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 12, weight: editable ? .semibold : .medium))
                    .foregroundColor(muted ? DrumXYTheme.onSurfaceMuted : DrumXYTheme.onSurface)
                    .lineLimit(1)

                if editable {
                    Button {
                        if group == .kick { vm.toggleCustomKickLock() }
                        else if group == .snare { vm.toggleCustomSnareLock() }
                    } label: {
                        Text(isCustomLocked ? "Custom" : "Draw")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(isCustomLocked ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("Auto")
                        .font(.system(size: 10))
                        .foregroundColor(DrumXYTheme.onSurfaceMuted)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(height: editable ? 42 : 26)
    }

    @ViewBuilder
    private func stepRowGrid(group: DrumPartGroup, editable: Bool, range: Range<Int>) -> some View {
        let muted = vm.activeSlot.mutedGroups.contains(group)
        let steps = vm.previewGrid.lanes[group] ?? Array(repeating: 0, count: vm.previewGrid.stepCount)
        let count = max(1, range.count)
        let rowH: CGFloat = editable ? 42 : 26

        let rowContent = HStack(spacing: 1.5) {
            ForEach(range, id: \.self) { step in
                let vel = (step < steps.count) ? steps[step] : 0
                let isPlayhead = vm.isPlaying && (vm.currentStep == step)
                let isFill = vm.previewGrid.fillStepIndices.contains(step)
                let isBarStart = (step % 16 == 0)
                let isBeat = (step % 4 == 0)

                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(
                            isPlayhead
                                ? DrumXYTheme.secondaryContainer
                                : (isFill
                                    ? DrumXYTheme.primaryContainer
                                    : (isBeat ? DrumXYTheme.surfaceContainerHigh : DrumXYTheme.surfaceBar))
                        )
                        .overlay(alignment: .leading) {
                            if isBarStart && step > range.lowerBound {
                                Rectangle()
                                    .fill(DrumXYTheme.outline)
                                    .frame(width: 1)
                            }
                        }

                    if vel > 0 && !muted {
                        let frac = max(0.24, min(1.0, CGFloat(vel) / 127.0))
                        RoundedRectangle(cornerRadius: 2)
                            .fill(editable ? DrumXYTheme.primary : DrumXYTheme.accentViolet)
                            .frame(height: max(5, (rowH - 4) * frac))
                            .padding(1.5)
                    }
                }
            }
        }
        .frame(height: rowH)

        if editable {
            GeometryReader { geo in
                let cellW = max(1, geo.size.width / CGFloat(count))
                rowContent
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let localIdx = max(0, min(count - 1, Int(value.location.x / cellW)))
                                let stepIdx = range.lowerBound + localIdx
                                if value.translation.width == 0 && value.translation.height == 0 {
                                    if group == .kick { vm.cycleCustomKickStep(stepIdx) }
                                    else if group == .snare { vm.cycleCustomSnareStep(stepIdx) }
                                } else {
                                    if group == .kick { vm.setCustomKickStep(stepIdx, level: brushLevel) }
                                    else if group == .snare { vm.setCustomSnareStep(stepIdx, level: brushLevel) }
                                }
                            }
                    )
            }
            .frame(height: rowH)
        } else {
            rowContent
        }
    }

    private func brushPill(_ title: String, level: Int) -> some View {
        let active = (brushLevel == level)
        return Button {
            brushLevel = level
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                .foregroundColor(active ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(active ? (level == 0 ? DrumXYTheme.errorContainer : DrumXYTheme.primaryContainer) : Color.clear)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func barLengthPill(_ bars: Int) -> some View {
        let active = (vm.exportBarCount == bars)
        return Button {
            vm.setExportBarCount(bars)
        } label: {
            Text("\(bars) Bars")
                .font(.system(size: 11.5, weight: active ? .semibold : .medium).monospacedDigit())
                .foregroundColor(active ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(active ? DrumXYTheme.primaryContainer : Color.clear)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text)
                .font(.system(size: 11))
                .foregroundColor(DrumXYTheme.onSurfaceVariant)
        }
    }
}
