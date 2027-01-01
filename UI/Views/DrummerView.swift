import SwiftUI

/// Main Session Drummer console (Requirements 1, 2, 3, 5, 6, 11 + v1.5.0 Lock K/S Hybridizer).
/// Redesigned in Material 3 Dark + Purple: tonal surface elevation, sentence-case SF Pro typography,
/// compact dropdown groove chips, zero duplicate mini-grid clutter, and full quick-access pattern strips.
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
            VStack(spacing: 12) {
                // Quick-access 13-Genre Filter Chip Strip
                genreStrip

                if isWide {
                    HStack(alignment: .top, spacing: 12) {
                        // Left Column: 3 Drummers + Quick-access 15 Genre / 15 Drummer Patterns
                        VStack(spacing: 12) {
                            drummerSelectorPanel
                            patternBrowserPanel
                        }
                        .frame(width: min(328, availableWidth * 0.35))

                        // Right Column: XY Performance + Macros + Compact Groove Chips + Kit Parts
                        VStack(spacing: 12) {
                            HStack(alignment: .top, spacing: 12) {
                                xyAndActionsPanel
                                    .frame(maxWidth: .infinity)
                                macrosPanel
                                    .frame(width: min(300, availableWidth * 0.32))
                            }
                            grooveAndFillPanel
                            partMuteStripPanel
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
                }
            }
            .padding(12)
        }
        .background(DrumXYTheme.background)
    }

    // MARK: - 13 Genres Quick-Access Filter Chip Strip
    private var genreStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(DrumGenre.allCases) { genre in
                    let selected = (vm.activeSlot.genre == genre)
                    Button {
                        vm.selectGenre(genre)
                    } label: {
                        HStack(spacing: 5) {
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(DrumXYTheme.primary)
                            }
                            Text(genre.rawValue)
                                .font(.system(size: 12, weight: selected ? .semibold : .medium))
                                .foregroundColor(selected ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(selected ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainer)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 3 Drummers Per Genre
    private var drummerSelectorPanel: some View {
        let drummers = vm.activeSlot.genre.drummers
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeaderLabel("Drummer", trailing: vm.activeSlot.genre.rawValue)

            HStack(spacing: 8) {
                ForEach(drummers) { drummer in
                    let selected = (vm.activeSlot.drummerId == drummer.id)
                    Button {
                        vm.selectDrummer(drummer)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(drummer.name)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(selected ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurface)
                                .lineLimit(1)
                            Text(drummer.roleTitle)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(selected ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .background(selected ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainer)
                        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusMedium))
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(vm.currentDrummer.bio)
                .font(.system(size: 11.5))
                .foregroundColor(DrumXYTheme.onSurfaceVariant)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    // MARK: - Quick-Access 15 Genre Patterns + 15 Drummer-Unique Patterns Browser
    private var patternBrowserPanel: some View {
        let patterns = (vm.patternBankTab == .genre) ? vm.availableGenrePatterns : vm.availableDrummerPatterns
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                SectionHeaderLabel("Patterns", trailing: vm.activeSlot.kickSnareLocked ? "Hybridizing over locked K/S" : nil)
            }

            // Material 3 Pill Segmented Switcher
            HStack(spacing: 3) {
                ForEach(PatternBankTab.allCases) { tab in
                    let active = (vm.patternBankTab == tab)
                    Button {
                        vm.patternBankTab = tab
                    } label: {
                        Text(tab.rawValue)
                            .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                            .foregroundColor(active ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
                            .frame(maxWidth: .infinity)
                            .frame(height: 28)
                            .background(active ? DrumXYTheme.primaryContainer : Color.clear)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(DrumXYTheme.surfaceContainer)
            .clipShape(Capsule())

            // Clean borderless list inside tonal surface
            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 2) {
                    ForEach(patterns) { pat in
                        let selected = (vm.activeSlot.patternId == pat.id)
                        Button {
                            vm.selectPattern(pat)
                        } label: {
                            HStack(spacing: 10) {
                                Text(String(format: "%02d", pat.indexInGroup + 1))
                                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                                    .foregroundColor(selected ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                                    .frame(width: 20, alignment: .leading)

                                Text(pat.name)
                                    .font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                                    .foregroundColor(selected ? DrumXYTheme.onSecondaryContainer : DrumXYTheme.onSurface)
                                    .lineLimit(1)

                                Spacer()

                                Text(pat.feelTag)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(selected ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(selected ? DrumXYTheme.secondaryContainer : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusSmall))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(height: isWide ? 316 : 210)
        }
        .padding(14)
        .background(DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    // MARK: - XY Performance Pad + Regenerate / Lock K/S Hybridizer / Reset
    private var xyAndActionsPanel: some View {
        let def = vm.currentPattern.defaultMacros
        let ksLocked = vm.activeSlot.kickSnareLocked

        return VStack(alignment: .leading, spacing: 10) {
            SectionHeaderLabel("Performance", trailing: vm.currentPattern.name)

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
            .frame(height: isWide ? 206 : 186)

            // Clean 3-action Material 3 toolbar: Regenerate · Lock K/S · Reset
            HStack(spacing: 8) {
                // Regenerate Variant (Filled Tonal primary region action)
                Button {
                    vm.regeneratePatternVariant()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Regenerate")
                            .font(.system(size: 12, weight: .semibold))
                        if vm.activeSlot.variantCounter > 0 {
                            Text("v\(vm.activeSlot.variantCounter)")
                                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                                .foregroundColor(DrumXYTheme.primary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(DrumXYTheme.primaryContainer.opacity(0.75))
                                .clipShape(Capsule())
                        }
                    }
                    .foregroundColor(DrumXYTheme.onSecondaryContainer)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .frame(maxWidth: .infinity)
                    .background(DrumXYTheme.secondaryContainer)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                if vm.activeSlot.variantCounter > 0 {
                    Button {
                        vm.clearPatternVariant()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(DrumXYTheme.onSurfaceVariant)
                            .frame(width: 34, height: 34)
                            .background(DrumXYTheme.surfaceContainerHigh)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Restore Original Pattern")
                }

                // v1.5.0 One-Tap Lock K/S Groove Hybridizer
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
                    .padding(.horizontal, 13)
                    .frame(height: 34)
                    .background(ksLocked ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainerHigh)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                // Quiet Reset button
                Button {
                    vm.resetAllMacrosToPatternDefault()
                } label: {
                    Text("Reset")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .background(DrumXYTheme.surfaceContainer)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            if ksLocked, let source = vm.activeSlot.lockedKickSnareSourceName {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10.5))
                        .foregroundColor(DrumXYTheme.primary)
                    Text("Locked Kick & Snare from \(source) — browse any drummer to layer grooves.")
                        .font(.system(size: 11))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.top, 2)
            }
        }
        .padding(14)
        .background(DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    // MARK: - 5 Session Drummer Macro Controls (Double-Tap Reset)
    private var macrosPanel: some View {
        let def = vm.currentPattern.defaultMacros
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeaderLabel("Macros", trailing: "2× tap reset")

            VStack(spacing: 18) {
                HStack(spacing: 6) {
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

                HStack(spacing: 6) {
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
                        title: "Fill Comp",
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
            .padding(.vertical, 6)

            Spacer(minLength: 0)
        }
        .padding(14)
        .background(DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    // MARK: - Consolidated Material 3 Groove & Fill Dropdown Chips (replaces 26-pill wall)
    private var grooveAndFillPanel: some View {
        let s = vm.activeSlot
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeaderLabel("Groove & Fill")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    // Time Feel dropdown chip
                    Menu {
                        ForEach(TimeFeelMode.allCases) { mode in
                            Button {
                                vm.setTimeFeel(mode)
                            } label: {
                                HStack {
                                    Text(timeFeelFullName(mode))
                                    if s.timeFeel == mode { Image(systemName: "checkmark") }
                                }
                            }
                        }
                    } label: {
                        dropdownChip(prefix: "Time", value: s.timeFeel.rawValue, modified: s.timeFeel != .normal)
                    }

                    // Lead Hand dropdown chip
                    Menu {
                        ForEach(LeadHandOverride.allCases) { lead in
                            Button {
                                vm.setLeadHand(lead)
                            } label: {
                                HStack {
                                    Text(lead.rawValue)
                                    if s.leadHand == lead { Image(systemName: "checkmark") }
                                }
                            }
                        }
                    } label: {
                        dropdownChip(prefix: "Lead", value: s.leadHand.rawValue, modified: s.leadHand != .auto)
                    }

                    // Hand Subdivision Rate dropdown chip
                    Menu {
                        ForEach(HandSubdivisionOverride.allCases) { rate in
                            Button {
                                vm.setHandRate(rate)
                            } label: {
                                HStack {
                                    Text(rate.rawValue)
                                    if s.handRate == rate { Image(systemName: "checkmark") }
                                }
                            }
                        }
                    } label: {
                        dropdownChip(prefix: "Rate", value: s.handRate.rawValue, modified: s.handRate != .auto)
                    }

                    // Fill Style dropdown chip
                    Menu {
                        ForEach(FillCharacterOverride.allCases) { ft in
                            Button {
                                vm.setFillType(ft)
                            } label: {
                                HStack {
                                    Text(ft.rawValue)
                                    if s.fillType == ft { Image(systemName: "checkmark") }
                                }
                            }
                        }
                    } label: {
                        dropdownChip(prefix: "Fill", value: s.fillType.rawValue, modified: s.fillType != .auto)
                    }

                    // Crash Placement dropdown chip
                    Menu {
                        ForEach(CrashPlacementMode.allCases) { cp in
                            Button {
                                vm.setCrashPlacement(cp)
                            } label: {
                                HStack {
                                    Text(cp.rawValue)
                                    if s.crashPlacement == cp { Image(systemName: "checkmark") }
                                }
                            }
                        }
                    } label: {
                        dropdownChip(prefix: "Crash", value: s.crashPlacement.rawValue, modified: s.crashPlacement != .auto)
                    }

                    // Snare Flams toggle chip
                    Button {
                        vm.toggleFlams()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: s.flamsEnabled ? "checkmark" : "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(s.flamsEnabled ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                            Text("Flams")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(s.flamsEnabled ? DrumXYTheme.onSecondaryContainer : DrumXYTheme.onSurfaceMuted)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(s.flamsEnabled ? DrumXYTheme.secondaryContainer : DrumXYTheme.surfaceContainer)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    private func dropdownChip(prefix: String, value: String, modified: Bool) -> some View {
        HStack(spacing: 5) {
            Text(prefix)
                .font(.system(size: 11.5, weight: .regular))
                .foregroundColor(modified ? DrumXYTheme.onPrimaryContainer.opacity(0.8) : DrumXYTheme.onSurfaceMuted)
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(modified ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurface)
            Image(systemName: "chevron.down")
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(modified ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
        }
        .padding(.horizontal, 12)
        .frame(height: 32)
        .background(modified ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainer)
        .clipShape(Capsule())
    }

    private func timeFeelFullName(_ mode: TimeFeelMode) -> String {
        switch mode {
        case .halfTime: return "½× Half-Time"
        case .normal: return "1× Normal"
        case .doubleTime: return "2× Double-Time"
        }
    }

    // MARK: - Requirement 6: Per-Part Enable/Disable Toggles (Clean Material 3 Filter Chips)
    private var partMuteStripPanel: some View {
        let activeCustoms = DrumPartID.customParts
            .filter { vm.kitMap.config(for: $0).enabled && vm.kitMap.config(for: $0).customGroove != .off }
        let groups: [(DrumPartGroup, String)] = [
            (.kick, "Kick"),
            (.snare, "Snare"),
            (.hatOpen, "Open HH"),
            (.hatClosed, "Closed HH"),
            (.hatPedal, "Pedal HH"),
            (.toms, "Toms"),
            (.crash, "Crash"),
            (.ride, "Ride")
        ] + activeCustoms.map { ($0.group, vm.kitMap.config(for: $0).displayName) }

        return VStack(alignment: .leading, spacing: 10) {
            SectionHeaderLabel("Kit Parts", trailing: "Tap mute · Hold solo")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(groups, id: \.0) { group, label in
                        let muted = vm.activeSlot.mutedGroups.contains(group)
                        let hitActive = isGroupHit(group)

                        Button {
                            vm.togglePartGroupMute(group)
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(muted ? DrumXYTheme.onSurfaceMuted.opacity(0.35) : (hitActive ? Color.white : DrumXYTheme.primary))
                                    .frame(width: 6, height: 6)
                                Text(label)
                                    .font(.system(size: 12, weight: muted ? .regular : .medium))
                                    .foregroundColor(muted ? DrumXYTheme.onSurfaceMuted : DrumXYTheme.onSecondaryContainer)
                                    .strikethrough(muted, color: DrumXYTheme.onSurfaceMuted)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(muted ? DrumXYTheme.surfaceBar : (hitActive ? DrumXYTheme.primaryContainer : DrumXYTheme.secondaryContainer))
                            .clipShape(Capsule())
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
        .padding(14)
        .background(DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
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
