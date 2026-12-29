import SwiftUI

/// Full 4-bar (64-step) or 8-bar (128-step) visual Sequencer with direct Kick & Snare ONLY drawing (Requirement 4).
public struct SequencerView: View {
    @ObservedObject public var vm: DrumXYViewModel
    @State private var brushLevel: Int = 3 // 3=Loud, 2=Normal, 1=Ghost, 0=Erase
    @State private var selectedBarPage: Int? = nil // nil = Show ALL 4 or 8 bars; 0,1,2,3 = zoomed 2-bar page

    public init(vm: DrumXYViewModel) {
        self.vm = vm
    }

    private var totalBars: Int {
        vm.previewGrid.barCount
    }

    private var visibleStepRange: Range<Int> {
        let total = vm.previewGrid.stepCount
        if let page = selectedBarPage {
            let start = page * 32
            if start < total {
                return start..<min(total, start + 32)
            }
        }
        return 0..<total
    }

    private var lanes: [(DrumPartGroup, String, Bool)] {
        var base: [(DrumPartGroup, String, Bool)] = [
            (.crash,     "CRASH",    false),
            (.ride,      "RIDE",     false),
            (.hatOpen,   "OPEN HH",  false),
            (.hatClosed, "CLSD HH",  false),
            (.hatPedal,  "PDL HH",   false),
            (.toms,      "TOMS",     false),
            (.snare,     "SNARE",    true),
            (.kick,      "KICK",     true)
        ]
        for customPart in DrumPartID.customParts {
            let cfg = vm.kitMap.config(for: customPart)
            if cfg.enabled && cfg.customGroove != .off {
                base.insert((customPart.group, cfg.displayName.uppercased(), false), at: 0)
            }
        }
        return base
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 10) {
                // Header toolbar
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(vm.activeSlot.name.uppercased()) · \(vm.currentPattern.name)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(DrumXYTheme.textPrimary)
                            Text("Tap or drag in KICK & SNARE to draw. All other lanes follow the drummer (including bar 4/8 fills).")
                                .font(.system(size: 10))
                                .foregroundColor(DrumXYTheme.textSecondary)
                        }

                        Spacer()

                        // 4-Bar / 8-Bar length toggle (synced with top bar & live loop)
                        HStack(spacing: 1) {
                            barLengthPill(4)
                            barLengthPill(8)
                        }
                        .padding(2)
                        .background(DrumXYTheme.background)
                        .overlay(
                            RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                .stroke(DrumXYTheme.hairline, lineWidth: 1)
                        )
                        .cornerRadius(DrumXYTheme.cornerSmall)

                        // Regenerate hats/ghosts while keeping custom Kick/Snare locked
                        Button {
                            vm.regeneratePatternVariant()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 10, weight: .semibold))
                                Text("REGEN")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            }
                            .foregroundColor(DrumXYTheme.purpleBright)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(DrumXYTheme.purpleTint)
                            .overlay(
                                RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                    .stroke(DrumXYTheme.purple, lineWidth: 1)
                            )
                            .cornerRadius(DrumXYTheme.cornerSmall)
                        }
                        .buttonStyle(.plain)
                    }

                    // Second row: Clear Draw Brush Selector + Bar Range View Switcher + Custom K/S actions
                    HStack(spacing: 8) {
                        HStack(spacing: 3) {
                            Text("DRAW:")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(DrumXYTheme.textMuted)
                                .padding(.leading, 4)
                            brushPill("LOUD", level: 3)
                            brushPill("NORMAL", level: 2)
                            brushPill("GHOST", level: 1)
                            brushPill("ERASE", level: 0)
                        }
                        .padding(2)
                        .background(DrumXYTheme.background)
                        .overlay(
                            RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                .stroke(DrumXYTheme.hairline, lineWidth: 1)
                        )
                        .cornerRadius(DrumXYTheme.cornerSmall)

                        // View ALL 4/8 bars or zoom into any 2-bar pair
                        HStack(spacing: 2) {
                            pagePill("ALL \(totalBars)B", page: nil)
                            pagePill("1–2", page: 0)
                            pagePill("3–4", page: 1)
                            if totalBars == 8 {
                                pagePill("5–6", page: 2)
                                pagePill("7–8", page: 3)
                            }
                        }
                        .padding(2)
                        .background(DrumXYTheme.background)
                        .overlay(
                            RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                .stroke(DrumXYTheme.hairline, lineWidth: 1)
                        )
                        .cornerRadius(DrumXYTheme.cornerSmall)

                        Spacer()

                        if vm.activeSlot.customKS.kickEnabled || vm.activeSlot.customKS.snareEnabled {
                            Button {
                                vm.tileFirstTwoBarsCustomKickSnare()
                            } label: {
                                Text("REPEAT 1–2")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundColor(DrumXYTheme.purpleBright)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 5)
                                    .background(DrumXYTheme.background)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                            .stroke(DrumXYTheme.purple, lineWidth: 1)
                                    )
                                    .cornerRadius(DrumXYTheme.cornerSmall)
                            }
                            .buttonStyle(.plain)

                            Button {
                                vm.clearCustomKickSnare()
                            } label: {
                                Text("FOLLOW DRUMMER")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundColor(DrumXYTheme.textPrimary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 5)
                                    .background(DrumXYTheme.surfaceElevated)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                            .stroke(DrumXYTheme.hairlineStrong, lineWidth: 1)
                                    )
                                    .cornerRadius(DrumXYTheme.cornerSmall)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(10)
                .background(DrumXYTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerMedium)
                        .stroke(DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerMedium)

                // Full 4-Bar (64-step) or 8-Bar (128-step) Matrix Card
                sequencerMatrixCard

                // Legend footer
                HStack(spacing: 14) {
                    legendDot(color: DrumXYTheme.purpleBright, text: "Editable Kick / Snare (Loud · Normal · Ghost)")
                    legendDot(color: DrumXYTheme.purple, text: "Drummer Auto Hit")
                    legendDot(color: DrumXYTheme.purple.opacity(0.35), text: vm.activeSlot.fillType == .silentStop ? "Stop Zone" : "Fill Zone")
                    Spacer()
                    Text("\(vm.previewGrid.stepCount) STEPS · \(totalBars) BARS (16TH GRID)")
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundColor(DrumXYTheme.textMuted)
                }
                .padding(.horizontal, 4)
            }
            .padding(10)
        }
        .background(DrumXYTheme.background)
        .onChange(of: vm.exportBarCount) { _, newBars in
            if newBars == 4, let p = selectedBarPage, p >= 2 {
                selectedBarPage = nil
            }
        }
    }

    // MARK: - Matrix Card (Pinned Left Part Labels + Horizontally Scrollable Full 4B/8B Grid)
    private var sequencerMatrixCard: some View {
        let range = visibleStepRange
        let stepCount = range.count
        let isZoomedTwoBar = (selectedBarPage != nil)
        let minStepWidth: CGFloat = isZoomedTwoBar ? 20 : 18

        return HStack(alignment: .top, spacing: 6) {
            // Fixed Left Column: Part labels + mute + Custom/Auto badges
            VStack(spacing: 6) {
                Text("PART")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(DrumXYTheme.textMuted)
                    .frame(height: 16, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Rectangle().fill(DrumXYTheme.hairline).frame(height: 1)

                ForEach(lanes, id: \.0) { group, label, editable in
                    laneHeaderCell(group: group, label: label, editable: editable)
                }
            }
            .frame(width: 90)

            // Right Grid: fits width when zoomed 2B, or smoothly scrolls horizontally across all 4 or 8 bars!
            GeometryReader { geo in
                let desiredWidth = max(geo.size.width, CGFloat(stepCount) * minStepWidth)
                ScrollView(.horizontal, showsIndicators: !isZoomedTwoBar) {
                    VStack(spacing: 6) {
                        // Bar & Beat Ruler (marks Fill / Stop zones cleanly)
                        HStack(spacing: 2) {
                            ForEach(range, id: \.self) { step in
                                let isPlayhead = vm.isPlaying && (vm.currentStep == step)
                                let isFill = vm.previewGrid.fillStepIndices.contains(step)
                                let isFillStart = isFill && !vm.previewGrid.fillStepIndices.contains(step - 1)
                                let barNum = (step / 16) + 1
                                let beatInBar = ((step % 16) / 4) + 1
                                let isBarStart = (step % 16 == 0)
                                let isBeatStart = (step % 4 == 0)
                                let label: String = {
                                    if isFillStart { return vm.activeSlot.fillType == .silentStop ? "STOP" : "FILL" }
                                    if isBarStart { return "B\(barNum)" }
                                    if isBeatStart { return ".\(beatInBar)" }
                                    return ""
                                }()
                                Text(label)
                                    .font(.system(size: isBarStart || isFillStart ? 9 : 8, weight: .bold, design: .monospaced))
                                    .foregroundColor(isPlayhead ? .white : (isFill ? DrumXYTheme.purpleBright : (isBarStart ? DrumXYTheme.textPrimary : DrumXYTheme.textMuted)))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(isFill ? DrumXYTheme.purple.opacity(0.18) : Color.clear)
                                    .cornerRadius(2)
                            }
                        }
                        .frame(height: 16)

                        Rectangle().fill(DrumXYTheme.hairline).frame(height: 1)

                        // Step rows
                        ForEach(lanes, id: \.0) { group, _, editable in
                            stepRowGrid(group: group, editable: editable, range: range, totalWidth: desiredWidth)
                        }
                    }
                    .frame(width: desiredWidth)
                }
            }
            .frame(height: matrixTotalHeight)
        }
        .padding(10)
        .background(DrumXYTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: DrumXYTheme.cornerMedium)
                .stroke(DrumXYTheme.hairline, lineWidth: 1)
        )
        .cornerRadius(DrumXYTheme.cornerMedium)
    }

    private var matrixTotalHeight: CGFloat {
        // Header (16) + divider (1) + spacing + lanes (editable 38, auto 26)
        let laneHeights: CGFloat = lanes.reduce(0) { acc, item in
            acc + (item.2 ? 38 : 26) + 6
        }
        return 16 + 1 + 12 + laneHeights
    }

    private func laneHeaderCell(group: DrumPartGroup, label: String, editable: Bool) -> some View {
        let muted = vm.activeSlot.mutedGroups.contains(group)
        let isCustomLocked: Bool = (group == .kick && vm.activeSlot.customKS.kickEnabled)
            || (group == .snare && vm.activeSlot.customKS.snareEnabled)

        return HStack(spacing: 5) {
            Button {
                vm.togglePartGroupMute(group)
            } label: {
                Circle()
                    .fill(muted ? DrumXYTheme.textMuted.opacity(0.35) : (editable ? DrumXYTheme.purpleBright : DrumXYTheme.purple))
                    .frame(width: 7, height: 7)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(muted ? DrumXYTheme.textMuted : DrumXYTheme.textPrimary)
                    .lineLimit(1)

                if editable {
                    Button {
                        if group == .kick { vm.toggleCustomKickLock() }
                        else if group == .snare { vm.toggleCustomSnareLock() }
                    } label: {
                        Text(isCustomLocked ? "CUSTOM" : "DRAW")
                            .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                            .foregroundColor(isCustomLocked ? DrumXYTheme.purpleBright : DrumXYTheme.textMuted)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("AUTO")
                        .font(.system(size: 7.5, weight: .medium, design: .monospaced))
                        .foregroundColor(DrumXYTheme.textMuted)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(height: editable ? 38 : 26)
    }

    private func stepRowGrid(group: DrumPartGroup, editable: Bool, range: Range<Int>, totalWidth: CGFloat) -> some View {
        let muted = vm.activeSlot.mutedGroups.contains(group)
        let steps = vm.previewGrid.lanes[group] ?? Array(repeating: 0, count: vm.previewGrid.stepCount)
        let count = max(1, range.count)
        let cellW = totalWidth / CGFloat(count)

        return HStack(spacing: 2) {
            ForEach(range, id: \.self) { step in
                let vel = (step < steps.count) ? steps[step] : 0
                let isPlayhead = vm.isPlaying && (vm.currentStep == step)
                let isFill = vm.previewGrid.fillStepIndices.contains(step)
                let isBarStart = (step % 16 == 0)
                let isBeat = (step % 4 == 0)

                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(isPlayhead ? DrumXYTheme.purple.opacity(0.32) : (isFill ? DrumXYTheme.purple.opacity(0.13) : (isBeat ? DrumXYTheme.surfaceElevated : DrumXYTheme.background)))
                        .overlay(
                            RoundedRectangle(cornerRadius: 2)
                                .stroke(isFill ? DrumXYTheme.purple.opacity(0.55) : (isBarStart ? DrumXYTheme.purple.opacity(0.65) : (editable ? DrumXYTheme.hairline : DrumXYTheme.hairline.opacity(0.45))),
                                        lineWidth: isBarStart ? 1.2 : 0.7)
                        )

                    if vel > 0 && !muted {
                        let frac = max(0.22, min(1.0, CGFloat(vel) / 127.0))
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(editable ? DrumXYTheme.purpleBright : DrumXYTheme.purple)
                            .frame(height: max(5, (editable ? 34 : 22) * frac))
                            .padding(2)
                    }
                }
            }
        }
        .frame(height: editable ? 38 : 26)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard editable else { return }
                    let localIdx = max(0, min(count - 1, Int(value.location.x / max(1, cellW))))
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

    private func brushPill(_ title: String, level: Int) -> some View {
        let active = (brushLevel == level)
        return Button {
            brushLevel = level
        } label: {
            Text(title)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundColor(active ? .white : DrumXYTheme.textSecondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(active ? DrumXYTheme.purple : Color.clear)
                .cornerRadius(3)
        }
        .buttonStyle(.plain)
    }

    private func barLengthPill(_ bars: Int) -> some View {
        let active = (vm.exportBarCount == bars)
        return Button {
            vm.setExportBarCount(bars)
        } label: {
            Text("\(bars) BARS")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(active ? .white : DrumXYTheme.textMuted)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(active ? DrumXYTheme.purple : Color.clear)
                .cornerRadius(3)
        }
        .buttonStyle(.plain)
    }

    private func pagePill(_ title: String, page: Int?) -> some View {
        let active = (selectedBarPage == page)
        return Button {
            selectedBarPage = page
        } label: {
            Text(title)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundColor(active ? .white : DrumXYTheme.textSecondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(active ? DrumXYTheme.purple : Color.clear)
                .cornerRadius(3)
        }
        .buttonStyle(.plain)
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text)
                .font(.system(size: 9.5))
                .foregroundColor(DrumXYTheme.textSecondary)
        }
    }
}
