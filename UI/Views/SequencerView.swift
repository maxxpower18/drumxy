import SwiftUI

/// Material 3 Dark full 4-bar (64-step) or 8-bar (128-step) visual Sequencer
/// with direct Kick & Snare ONLY drawing (Requirement 4) and synced Lock K/S state.
/// In "All 8B" mode, renders Bars 1–4 and Bars 5–8 as two clean full-width stacked banks
/// so all 8 bars are completely visible and drawable with zero horizontal scroll conflict.
public struct SequencerView: View {
    @ObservedObject public var vm: DrumXYViewModel
    @State private var brushLevel: Int = 3 // 3=Loud, 2=Normal, 1=Ghost, 0=Erase
    @State private var selectedBarPage: Int? = nil // nil = All 4 or 8 bars; 0..3 = zoomed 2-bar view

    public init(vm: DrumXYViewModel) {
        self.vm = vm
    }

    private var totalBars: Int {
        vm.previewGrid.barCount
    }

    /// Returns one 2-bar range when zoomed, one 4-bar bank for All 4B,
    /// or two stacked 4-bar banks (Bars 1–4 + Bars 5–8) for All 8B!
    private var visibleBankRanges: [(title: String, range: Range<Int>)] {
        let total = vm.previewGrid.stepCount
        if let page = selectedBarPage {
            let start = page * 32
            if start < total {
                let startBar = page * 2 + 1
                let endBar = min(totalBars, startBar + 1)
                return [("Bars \(startBar)–\(endBar)", start..<min(total, start + 32))]
            }
        }
        if totalBars == 8 && total >= 128 {
            return [
                ("Bars 1–4", 0..<64),
                ("Bars 5–8", 64..<128)
            ]
        }
        return [("Bars 1–\(totalBars)", 0..<total)]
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
        for customPart in DrumPartID.customParts {
            let cfg = vm.kitMap.config(for: customPart)
            if cfg.enabled && cfg.customGroove != .off {
                base.insert((customPart.group, cfg.displayName, false), at: 0)
            }
        }
        return base
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(spacing: 12) {
                // Header toolbar panel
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
                        .background(DrumXYTheme.surfaceContainer)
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
                            .foregroundColor(ksLocked ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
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
                            .foregroundColor(DrumXYTheme.onSecondaryContainer)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(DrumXYTheme.secondaryContainer)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    // Second row: Draw Brush Selector + Bar Range View Switcher + Custom K/S actions
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            HStack(spacing: 2) {
                                Text("Draw")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(DrumXYTheme.onSurfaceMuted)
                                    .padding(.horizontal, 8)
                                brushPill("Loud", level: 3)
                                brushPill("Normal", level: 2)
                                brushPill("Ghost", level: 1)
                                brushPill("Erase", level: 0)
                            }
                            .padding(3)
                            .background(DrumXYTheme.surfaceContainer)
                            .clipShape(Capsule())

                            // View All 4/8 bars or zoom into any 2-bar pair
                            HStack(spacing: 2) {
                                pagePill("All \(totalBars)B", page: nil)
                                pagePill("1–2", page: 0)
                                pagePill("3–4", page: 1)
                                if totalBars == 8 {
                                    pagePill("5–6", page: 2)
                                    pagePill("7–8", page: 3)
                                }
                            }
                            .padding(3)
                            .background(DrumXYTheme.surfaceContainer)
                            .clipShape(Capsule())

                            if vm.activeSlot.customKS.kickEnabled || vm.activeSlot.customKS.snareEnabled {
                                Button {
                                    vm.tileFirstTwoBarsCustomKickSnare()
                                } label: {
                                    Text("Repeat 1–2")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(DrumXYTheme.onSecondaryContainer)
                                        .padding(.horizontal, 11)
                                        .frame(height: 30)
                                        .background(DrumXYTheme.secondaryContainer)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)

                                Button {
                                    vm.clearCustomKickSnare()
                                } label: {
                                    Text("Follow Drummer")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                                        .padding(.horizontal, 11)
                                        .frame(height: 30)
                                        .background(DrumXYTheme.surfaceContainerHigh)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(14)
                .background(DrumXYTheme.surfaceContainerLow)
                .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))

                // Full-width Matrix Bank(s): 1 bank for 4B or 2B zoom; 2 stacked banks (Bars 1–4 & Bars 5–8) for All 8B!
                ForEach(Array(visibleBankRanges.enumerated()), id: \.offset) { _, bank in
                    sequencerMatrixCard(bankTitle: bank.title, range: bank.range)
                }

                // Quiet Legend footer
                HStack(spacing: 16) {
                    legendDot(color: DrumXYTheme.primary, text: "Editable Kick & Snare")
                    legendDot(color: DrumXYTheme.accentViolet, text: "Drummer Auto")
                    legendDot(color: DrumXYTheme.primaryContainer, text: vm.activeSlot.fillType == .silentStop ? "Stop Zone" : "Fill Zone")
                    Spacer()
                    Text("\(vm.previewGrid.stepCount) steps · \(totalBars) bars")
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundColor(DrumXYTheme.onSurfaceMuted)
                }
                .padding(.horizontal, 6)
            }
            .padding(12)
        }
        .background(DrumXYTheme.background)
        .onChange(of: vm.exportBarCount) { _, newBars in
            if newBars == 4, let p = selectedBarPage, p >= 2 {
                selectedBarPage = nil
            }
        }
    }

    // MARK: - Single Matrix Bank Card (Full-width fit, zero horizontal scroll conflict!)
    private func sequencerMatrixCard(bankTitle: String, range: Range<Int>) -> some View {
        let isPlayheadInBank = vm.isPlaying && range.contains(vm.currentStep)

        return VStack(alignment: .leading, spacing: 8) {
            if visibleBankRanges.count > 1 {
                HStack(spacing: 6) {
                    Circle()
                        .fill(isPlayheadInBank ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted.opacity(0.45))
                        .frame(width: 6, height: 6)
                    Text(bankTitle)
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundColor(isPlayheadInBank ? DrumXYTheme.primary : DrumXYTheme.onSurfaceVariant)
                    Spacer()
                }
            }

            HStack(alignment: .top, spacing: 10) {
                // Fixed Left Column: Part labels + mute + Custom/Auto indicator
                VStack(spacing: 5) {
                    Text("Part")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(DrumXYTheme.onSurfaceMuted)
                        .frame(height: 18, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1)

                    ForEach(lanes, id: \.0) { group, label, editable in
                        laneHeaderCell(group: group, label: label, editable: editable)
                    }
                }
                .frame(width: 92)

                // Right Grid: fits container width cleanly (64 steps for 4-bar bank, 32 steps for 2-bar zoom)
                VStack(spacing: 5) {
                    // Bar & Beat Ruler
                    HStack(spacing: 1.5) {
                        ForEach(range, id: \.self) { step in
                            let isPlayhead = vm.isPlaying && (vm.currentStep == step)
                            let isFill = vm.previewGrid.fillStepIndices.contains(step)
                            let isFillStart = isFill && !vm.previewGrid.fillStepIndices.contains(step - 1)
                            let barNum = (step / 16) + 1
                            let beatInBar = ((step % 16) / 4) + 1
                            let isBarStart = (step % 16 == 0)
                            let isBeatStart = (step % 4 == 0)
                            let label: String = {
                                if isFillStart { return vm.activeSlot.fillType == .silentStop ? "S" : "F" }
                                if isBarStart { return "B\(barNum)" }
                                if isBeatStart && range.count <= 32 { return ".\(beatInBar)" }
                                return ""
                            }()
                            Text(label)
                                .font(.system(size: isBarStart || isFillStart ? 9.5 : 8.5, weight: isBarStart || isFillStart ? .semibold : .medium).monospacedDigit())
                                .foregroundColor(isPlayhead ? DrumXYTheme.onSurface : (isFill ? DrumXYTheme.primary : (isBarStart ? DrumXYTheme.onSurface : DrumXYTheme.onSurfaceMuted)))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(isFill ? DrumXYTheme.primaryContainer.opacity(0.45) : Color.clear)
                                .clipShape(RoundedRectangle(cornerRadius: 2))
                        }
                    }
                    .frame(height: 18)

                    Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1)

                    // Step rows
                    ForEach(lanes, id: \.0) { group, _, editable in
                        stepRowGrid(group: group, editable: editable, range: range)
                    }
                }
                .frame(maxWidth: .infinity)
            }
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
                    .fill(muted ? DrumXYTheme.onSurfaceMuted.opacity(0.3) : (editable ? DrumXYTheme.primary : DrumXYTheme.accentViolet))
                    .frame(width: 8, height: 8)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 11.5, weight: editable ? .semibold : .medium))
                    .foregroundColor(muted ? DrumXYTheme.onSurfaceMuted : DrumXYTheme.onSurface)
                    .lineLimit(1)

                if editable {
                    Button {
                        if group == .kick { vm.toggleCustomKickLock() }
                        else if group == .snare { vm.toggleCustomSnareLock() }
                    } label: {
                        Text(isCustomLocked ? "Custom" : "Draw")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(isCustomLocked ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("Auto")
                        .font(.system(size: 9.5))
                        .foregroundColor(DrumXYTheme.onSurfaceMuted)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(height: editable ? 38 : 24)
    }

    @ViewBuilder
    private func stepRowGrid(group: DrumPartGroup, editable: Bool, range: Range<Int>) -> some View {
        let muted = vm.activeSlot.mutedGroups.contains(group)
        let steps = vm.previewGrid.lanes[group] ?? Array(repeating: 0, count: vm.previewGrid.stepCount)
        let count = max(1, range.count)
        let rowH: CGFloat = editable ? 38 : 24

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
                                ? DrumXYTheme.primary.opacity(0.28)
                                : (isFill
                                    ? DrumXYTheme.primaryContainer.opacity(0.32)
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
            // Read-only Auto lanes carry NO DragGesture so vertical page scrolling stays 100% smooth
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
                .frame(height: 26)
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

    private func pagePill(_ title: String, page: Int?) -> some View {
        let active = (selectedBarPage == page)
        return Button {
            selectedBarPage = page
        } label: {
            Text(title)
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
