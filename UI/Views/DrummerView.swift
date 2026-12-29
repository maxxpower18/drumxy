import SwiftUI

/// Main Session Drummer console (Requirements 1, 2, 3, 5, 6, 11).
public struct DrummerView: View {
    @ObservedObject public var vm: DrumXYViewModel
    public let availableWidth: CGFloat

    public init(vm: DrumXYViewModel, availableWidth: CGFloat) {
        self.vm = vm
        self.availableWidth = availableWidth
    }

    private var isWide: Bool { availableWidth >= 700 }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 10) {
                // 12-Genre Selector Strip
                genreStrip

                if isWide {
                    HStack(alignment: .top, spacing: 10) {
                        // Left Column: 3 Drummers + 15 Genre / 15 Drummer Patterns
                        VStack(spacing: 10) {
                            drummerSelectorPanel
                            patternBrowserPanel
                        }
                        .frame(width: min(330, availableWidth * 0.36))

                        // Right Column: XY Pad + Regenerate/Default + 5 Macros + Groove/Fill + Kit Part Toggles
                        VStack(spacing: 10) {
                            HStack(alignment: .top, spacing: 10) {
                                xyAndActionsPanel
                                    .frame(maxWidth: .infinity)
                                macrosPanel
                                    .frame(width: min(340, availableWidth * 0.34))
                            }
                            grooveAndFillPanel
                            partMuteStripPanel
                            compactSequencerPreview
                        }
                    }
                } else {
                    // Compact / Resized AUv3 Window Stack
                    drummerSelectorPanel
                    xyAndActionsPanel
                    macrosPanel
                    grooveAndFillPanel
                    partMuteStripPanel
                    patternBrowserPanel
                    compactSequencerPreview
                }
            }
            .padding(10)
        }
        .background(DrumXYTheme.background)
    }

    // MARK: - 12 Genres Strip
    private var genreStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(DrumGenre.allCases) { genre in
                    let selected = (vm.activeSlot.genre == genre)
                    Button {
                        vm.selectGenre(genre)
                    } label: {
                        Text(genre.rawValue.uppercased())
                            .font(.system(size: 10, weight: selected ? .bold : .medium, design: .monospaced))
                            .tracking(0.6)
                            .foregroundColor(selected ? DrumXYTheme.textPrimary : DrumXYTheme.textSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(selected ? DrumXYTheme.purple : DrumXYTheme.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                    .stroke(selected ? DrumXYTheme.purpleBright : DrumXYTheme.hairline, lineWidth: 1)
                            )
                            .cornerRadius(DrumXYTheme.cornerSmall)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 3 Drummers Per Genre
    private var drummerSelectorPanel: some View {
        let drummers = vm.activeSlot.genre.drummers
        return VStack(alignment: .leading, spacing: 8) {
            SectionHeaderLabel("Drummer", trailing: vm.activeSlot.genre.rawValue)

            HStack(spacing: 6) {
                ForEach(drummers) { drummer in
                    let selected = (vm.activeSlot.drummerId == drummer.id)
                    Button {
                        vm.selectDrummer(drummer)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(drummer.name)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(selected ? DrumXYTheme.textPrimary : DrumXYTheme.textSecondary)
                                .lineLimit(1)
                            Text(drummer.roleTitle)
                                .font(.system(size: 9, weight: .medium, design: .monospaced))
                                .foregroundColor(selected ? DrumXYTheme.purpleBright : DrumXYTheme.textMuted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 7)
                        .background(selected ? DrumXYTheme.purpleTint : DrumXYTheme.background)
                        .overlay(
                            RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                .stroke(selected ? DrumXYTheme.purple : DrumXYTheme.hairline, lineWidth: 1)
                        )
                        .cornerRadius(DrumXYTheme.cornerSmall)
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(vm.currentDrummer.bio)
                .font(.system(size: 10.5))
                .foregroundColor(DrumXYTheme.textSecondary)
                .lineLimit(2)
        }
        .padding(10)
        .background(DrumXYTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: DrumXYTheme.cornerMedium)
                .stroke(DrumXYTheme.hairline, lineWidth: 1)
        )
        .cornerRadius(DrumXYTheme.cornerMedium)
    }

    // MARK: - 15 Genre Patterns + 15 Drummer-Unique Patterns Browser
    private var patternBrowserPanel: some View {
        let patterns = (vm.patternBankTab == .genre) ? vm.availableGenrePatterns : vm.availableDrummerPatterns
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(PatternBankTab.allCases) { tab in
                    let active = (vm.patternBankTab == tab)
                    Button {
                        vm.patternBankTab = tab
                    } label: {
                        Text(tab.rawValue.uppercased())
                            .font(.system(size: 9.5, weight: active ? .bold : .medium, design: .monospaced))
                            .tracking(0.8)
                            .foregroundColor(active ? DrumXYTheme.textPrimary : DrumXYTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(active ? DrumXYTheme.purpleTint : DrumXYTheme.background)
                            .overlay(
                                RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                    .stroke(active ? DrumXYTheme.purple : DrumXYTheme.hairline, lineWidth: 1)
                            )
                            .cornerRadius(DrumXYTheme.cornerSmall)
                    }
                    .buttonStyle(.plain)
                }
            }

            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 3) {
                    ForEach(patterns) { pat in
                        let selected = (vm.activeSlot.patternId == pat.id)
                        Button {
                            vm.selectPattern(pat)
                        } label: {
                            HStack(spacing: 8) {
                                Text(String(format: "%02d", pat.indexInGroup + 1))
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(selected ? DrumXYTheme.purpleBright : DrumXYTheme.textMuted)
                                    .frame(width: 18, alignment: .leading)

                                Text(pat.name)
                                    .font(.system(size: 11.5, weight: selected ? .semibold : .regular))
                                    .foregroundColor(selected ? DrumXYTheme.textPrimary : DrumXYTheme.textSecondary)
                                    .lineLimit(1)

                                Spacer()

                                Text(pat.feelTag)
                                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                                    .foregroundColor(selected ? DrumXYTheme.purpleBright : DrumXYTheme.textMuted)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(selected ? DrumXYTheme.purpleTint : DrumXYTheme.background)
                            .overlay(
                                RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                    .stroke(selected ? DrumXYTheme.purple : Color.clear, lineWidth: 1)
                            )
                            .cornerRadius(DrumXYTheme.cornerSmall)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(height: isWide ? 286 : 190)
        }
        .padding(10)
        .background(DrumXYTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: DrumXYTheme.cornerMedium)
                .stroke(DrumXYTheme.hairline, lineWidth: 1)
        )
        .cornerRadius(DrumXYTheme.cornerMedium)
    }

    // MARK: - XY Pad + Regenerate & Default Actions
    private var xyAndActionsPanel: some View {
        let def = vm.currentPattern.defaultMacros
        return VStack(alignment: .leading, spacing: 8) {
            SectionHeaderLabel("XY Performance", trailing: vm.currentPattern.name)

            XYPadView(
                xValue: Binding(
                    get: { vm.activeSlot.macros.xyComplexity },
                    set: { val in vm.updateMacros { $0.xyComplexity = val } }
                ),
                yValue: Binding(
                    get: { vm.activeSlot.macros.xyIntensity },
                    set: { val in vm.updateMacros { $0.xyIntensity = val } }
                ),
                defaultX: def.xyComplexity,
                defaultY: def.xyIntensity,
                onResetToDefault: { vm.resetXYToPatternDefault() }
            )
            .frame(height: 172)

            // Requirement 5 (Regenerate) & Requirement 11 (Reset Default)
            HStack(spacing: 6) {
                Button {
                    vm.regeneratePatternVariant()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 11, weight: .semibold))
                        Text("REGENERATE")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .tracking(0.8)
                        Spacer()
                        Text(vm.activeSlot.variantCounter == 0 ? "ORIG" : String(format: "VAR #%02d", vm.activeSlot.variantCounter))
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(DrumXYTheme.purpleBright)
                    }
                    .foregroundColor(DrumXYTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(DrumXYTheme.purpleTint)
                    .overlay(
                        RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                            .stroke(DrumXYTheme.purple, lineWidth: 1)
                    )
                    .cornerRadius(DrumXYTheme.cornerSmall)
                }
                .buttonStyle(.plain)

                if vm.activeSlot.variantCounter > 0 {
                    Button {
                        vm.clearPatternVariant()
                    } label: {
                        Text("ORIG")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(DrumXYTheme.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 8)
                            .background(DrumXYTheme.background)
                            .overlay(
                                RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                    .stroke(DrumXYTheme.hairline, lineWidth: 1)
                            )
                            .cornerRadius(DrumXYTheme.cornerSmall)
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    vm.resetAllMacrosToPatternDefault()
                } label: {
                    Text("DEFAULT")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(0.6)
                        .foregroundColor(DrumXYTheme.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(DrumXYTheme.background)
                        .overlay(
                            RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                .stroke(DrumXYTheme.hairlineStrong, lineWidth: 1)
                        )
                        .cornerRadius(DrumXYTheme.cornerSmall)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(DrumXYTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: DrumXYTheme.cornerMedium)
                .stroke(DrumXYTheme.hairline, lineWidth: 1)
        )
        .cornerRadius(DrumXYTheme.cornerMedium)
    }

    // MARK: - 5 Session Drummer Macro Controls (Double-Tap Reset)
    private var macrosPanel: some View {
        let def = vm.currentPattern.defaultMacros
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeaderLabel("Macros", trailing: "2× TAP RESET")

            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    RotaryKnobView(
                        title: "Humanize",
                        value: Binding(
                            get: { vm.activeSlot.macros.humanize },
                            set: { v in vm.updateMacros { $0.humanize = v } }
                        ),
                        defaultValue: def.humanize,
                        onResetToDefault: { vm.resetSingleMacro(\.humanize) }
                    )
                    .frame(maxWidth: .infinity)

                    RotaryKnobView(
                        title: "Swing",
                        value: Binding(
                            get: { vm.activeSlot.macros.swing },
                            set: { v in vm.updateMacros { $0.swing = v } }
                        ),
                        defaultValue: def.swing,
                        valueFormatter: { v in "\(Int((50.0 + v * 17.0).rounded()))%" },
                        onResetToDefault: { vm.resetSingleMacro(\.swing) }
                    )
                    .frame(maxWidth: .infinity)

                    RotaryKnobView(
                        title: "Ghosts",
                        value: Binding(
                            get: { vm.activeSlot.macros.ghostNotes },
                            set: { v in vm.updateMacros { $0.ghostNotes = v } }
                        ),
                        defaultValue: def.ghostNotes,
                        onResetToDefault: { vm.resetSingleMacro(\.ghostNotes) }
                    )
                    .frame(maxWidth: .infinity)
                }

                Rectangle()
                    .fill(DrumXYTheme.hairline)
                    .frame(height: 1)

                HStack(spacing: 8) {
                    RotaryKnobView(
                        title: "Fill Amt",
                        value: Binding(
                            get: { vm.activeSlot.macros.fillAmount },
                            set: { v in vm.updateMacros { $0.fillAmount = v } }
                        ),
                        defaultValue: def.fillAmount,
                        onResetToDefault: { vm.resetSingleMacro(\.fillAmount) }
                    )
                    .frame(maxWidth: .infinity)

                    RotaryKnobView(
                        title: "Fill Cmpx",
                        value: Binding(
                            get: { vm.activeSlot.macros.fillComplexity },
                            set: { v in vm.updateMacros { $0.fillComplexity = v } }
                        ),
                        defaultValue: def.fillComplexity,
                        onResetToDefault: { vm.resetSingleMacro(\.fillComplexity) }
                    )
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 4)
        }
        .padding(10)
        .background(DrumXYTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: DrumXYTheme.cornerMedium)
                .stroke(DrumXYTheme.hairline, lineWidth: 1)
        )
        .cornerRadius(DrumXYTheme.cornerMedium)
    }

    // MARK: - Groove Feel, Lead Hand, Subdivision, Fill Style, Crash Placement & Flams
    private var grooveAndFillPanel: some View {
        let s = vm.activeSlot
        return VStack(alignment: .leading, spacing: 7) {
            SectionHeaderLabel("Groove & Fill", trailing: "\(s.timeFeel.rawValue) · \(s.leadHand.rawValue.uppercased()) · \(s.fillType.rawValue.uppercased())")

            // Row 1: Time Feel (½x / 1x / 2x), Lead Hand Override, Hand Rate
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    controlGroup(title: "TIME") {
                        ForEach(TimeFeelMode.allCases) { mode in
                            miniOptionPill(mode.rawValue, active: s.timeFeel == mode) {
                                vm.setTimeFeel(mode)
                            }
                        }
                    }

                    controlGroup(title: "LEAD") {
                        ForEach(LeadHandOverride.allCases) { lead in
                            miniOptionPill(lead.rawValue.uppercased(), active: s.leadHand == lead) {
                                vm.setLeadHand(lead)
                            }
                        }
                    }

                    controlGroup(title: "RATE") {
                        ForEach(HandSubdivisionOverride.allCases) { rate in
                            miniOptionPill(rate.rawValue.uppercased(), active: s.handRate == rate) {
                                vm.setHandRate(rate)
                            }
                        }
                    }
                }
            }

            Rectangle().fill(DrumXYTheme.hairline).frame(height: 1)

            // Row 2: Fill Style Picker, Crash Placement, Snare Flams
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    controlGroup(title: "FILL") {
                        ForEach(FillCharacterOverride.allCases) { ft in
                            miniOptionPill(ft.rawValue.uppercased(), active: s.fillType == ft) {
                                vm.setFillType(ft)
                            }
                        }
                    }

                    controlGroup(title: "CRASH") {
                        ForEach(CrashPlacementMode.allCases) { cp in
                            miniOptionPill(cp.rawValue.uppercased(), active: s.crashPlacement == cp) {
                                vm.setCrashPlacement(cp)
                            }
                        }
                    }

                    controlGroup(title: "FLAMS") {
                        miniOptionPill(s.flamsEnabled ? "ON" : "OFF", active: s.flamsEnabled) {
                            vm.toggleFlams()
                        }
                    }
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
    }

    private func controlGroup<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 3) {
            Text(title)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundColor(DrumXYTheme.textMuted)
                .padding(.trailing, 2)
            HStack(spacing: 2) {
                content()
            }
            .padding(2)
            .background(DrumXYTheme.background)
            .overlay(
                RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                    .stroke(DrumXYTheme.hairline, lineWidth: 1)
            )
            .cornerRadius(DrumXYTheme.cornerSmall)
        }
    }

    private func miniOptionPill(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 8.5, weight: active ? .bold : .medium, design: .monospaced))
                .foregroundColor(active ? .white : DrumXYTheme.textSecondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(active ? DrumXYTheme.purple : Color.clear)
                .cornerRadius(3)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Requirement 6: Per-Part Enable/Disable Toggles (7 Base Parts + Active Custom Slots)
    private var partMuteStripPanel: some View {
        let activeCustoms = DrumPartID.customParts
            .filter { vm.kitMap.config(for: $0).enabled && vm.kitMap.config(for: $0).customGroove != .off }
        let groups: [(DrumPartGroup, String)] = [
            (.kick, "KICK"),
            (.snare, "SNARE"),
            (.hatOpen, "OPEN HH"),
            (.hatClosed, "CLSD HH"),
            (.hatPedal, "PDL HH"),
            (.toms, "TOMS"),
            (.crash, "CRASH"),
            (.ride, "RIDE")
        ] + activeCustoms.map { ($0.group, vm.kitMap.config(for: $0).displayName.uppercased()) }

        return VStack(alignment: .leading, spacing: 7) {
            SectionHeaderLabel("Kit Parts", trailing: "TAP MUTE · HOLD SOLO")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    ForEach(groups, id: \.0) { group, label in
                        let muted = vm.activeSlot.mutedGroups.contains(group)
                        let hitActive = isGroupHit(group)

                        Button {
                            vm.togglePartGroupMute(group)
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(muted ? DrumXYTheme.textMuted.opacity(0.4) : (hitActive ? Color.white : DrumXYTheme.purpleBright))
                                    .frame(width: 5, height: 5)
                                Text(label)
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(muted ? DrumXYTheme.textMuted : DrumXYTheme.textPrimary)
                                    .strikethrough(muted, color: DrumXYTheme.textMuted)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(muted ? DrumXYTheme.background : DrumXYTheme.purpleTint)
                            .overlay(
                                RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                    .stroke(muted ? DrumXYTheme.hairline : (hitActive ? DrumXYTheme.purpleBright : DrumXYTheme.purple), lineWidth: 1)
                            )
                            .cornerRadius(DrumXYTheme.cornerSmall)
                        }
                        .buttonStyle(.plain)
                        .simultaneousGesture(
                            LongPressGesture(minimumDuration: 0.35).onEnded { _ in
                                vm.soloPartGroup(group)
                            }
                        )
                    }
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
    }

    // MARK: - Compact Inline Sequencer Preview (Shows full 4B/8B overview + quick jump to full Sequencer)
    private var compactSequencerPreview: some View {
        let previewRows: [(DrumPartGroup, String, Bool)] = [
            (.crash, "CRS", false),
            (.ride, "RID", false),
            (.hatOpen, "HHO", false),
            (.hatClosed, "HHC", false),
            (.toms, "TOM", false),
            (.snare, "SNR", true),
            (.kick, "KIK", true)
        ]
        let totalSteps = vm.previewGrid.stepCount
        let previewSteps = min(totalSteps, 64) // Up to full 4 bars compactly; 8-bar full edit in Sequencer tab

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                SectionHeaderLabel("Pattern Preview (\(vm.previewGrid.barCount) Bars)", trailing: nil)
                if vm.activeSlot.customKS.kickEnabled || vm.activeSlot.customKS.snareEnabled {
                    Text("CUSTOM K/S")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundColor(DrumXYTheme.purpleBright)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(DrumXYTheme.purpleTint)
                        .cornerRadius(3)
                }
                Button {
                    vm.activePage = .sequencer
                } label: {
                    Text("FULL \(vm.previewGrid.barCount)B SEQ →")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(DrumXYTheme.purpleBright)
                }
                .buttonStyle(.plain)
            }

            VStack(spacing: 3) {
                ForEach(previewRows, id: \.0) { group, label, editable in
                    let steps = vm.previewGrid.lanes[group] ?? Array(repeating: 0, count: totalSteps)
                    let muted = vm.activeSlot.mutedGroups.contains(group)
                    HStack(spacing: 4) {
                        Text(label)
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(editable ? DrumXYTheme.purpleBright : DrumXYTheme.textMuted)
                            .frame(width: 26, alignment: .leading)

                        HStack(spacing: 1.5) {
                            ForEach(0..<previewSteps, id: \.self) { step in
                                let vel = (step < steps.count) ? steps[step] : 0
                                let isPlayhead = vm.isPlaying && (vm.currentStep == step)
                                let isBeatStart = (step % 4 == 0)
                                Rectangle()
                                    .fill(stepColor(vel: vel, editable: editable, muted: muted, isBeatStart: isBeatStart, isPlayhead: isPlayhead))
                                    .frame(height: 11)
                                    .cornerRadius(1.5)
                                    .onTapGesture {
                                        if group == .kick {
                                            vm.cycleCustomKickStep(step)
                                        } else if group == .snare {
                                            vm.cycleCustomSnareStep(step)
                                        }
                                    }
                            }
                        }
                    }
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
    }

    private func stepColor(vel: Int, editable: Bool, muted: Bool, isBeatStart: Bool, isPlayhead: Bool) -> Color {
        if vel > 0 && !muted {
            let norm = Double(vel) / 127.0
            if editable {
                return DrumXYTheme.purpleBright.opacity(0.38 + norm * 0.62)
            } else {
                return DrumXYTheme.purple.opacity(0.32 + norm * 0.55)
            }
        }
        if isPlayhead {
            return DrumXYTheme.hairlineStrong
        }
        return isBeatStart ? DrumXYTheme.surfaceElevated : DrumXYTheme.background
    }

    private func isGroupHit(_ group: DrumPartGroup) -> Bool {
        let mask = vm.recentHitMask
        guard mask != 0 else { return false }
        for part in DrumPartID.allCases where part.group == group {
            if (mask & (1 << part.partIndex)) != 0 { return true }
        }
        return false
    }
}
