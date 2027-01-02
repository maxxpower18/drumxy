import SwiftUI

/// Material 3 Expressive Dark Dashboard for DrumXY.
/// 3-column scannable layout on iPad landscape:
/// - Left: All 13 Genres in a crisp 2-column grid + 3 Drummers with acoustic trait chips
/// - Center: All 15 Patterns in a 3x5 visual tile grid (with rhythm silhouettes) + Groove & Fill + Kit Parts
/// - Right: XY Performance Station + Regenerate / Lock K/S / Reset + 5 Rotary Macros
/// 100% solid opaque Material 3 surfaces (zero glass, zero glow, zero horizontal scrolling).
public struct DrummerView: View {
    @ObservedObject public var vm: DrumXYViewModel
    public let availableWidth: CGFloat

    public init(vm: DrumXYViewModel, availableWidth: CGFloat) {
        self.vm = vm
        self.availableWidth = availableWidth
    }

    private var isDashboardWide: Bool { availableWidth >= 820 }
    private var isMediumWide: Bool { availableWidth >= 640 }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            Group {
                if isDashboardWide {
                    HStack(alignment: .top, spacing: 12) {
                        // Column 1: Genre Grid + 3 Drummers
                        VStack(spacing: 12) {
                            genreGridCard
                            drummerSelectorCard
                        }
                        .frame(width: min(268, max(224, availableWidth * 0.255)))

                        // Column 2: 15-Pattern Visual Grid + Groove Controls + Kit Parts
                        VStack(spacing: 12) {
                            patternGridCard
                            grooveAndFillCard
                            partMuteCard
                        }
                        .frame(maxWidth: .infinity)

                        // Column 3: XY Performance Pad + Actions + 5 Macros
                        VStack(spacing: 12) {
                            xyAndActionsCard
                            macrosCard
                        }
                        .frame(width: min(312, max(268, availableWidth * 0.305)))
                    }
                } else if isMediumWide {
                    // Two-column responsive dashboard
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 12) {
                            genreGridCard
                            drummerSelectorCard
                            patternGridCard
                        }
                        .frame(maxWidth: .infinity)

                        VStack(spacing: 12) {
                            xyAndActionsCard
                            macrosCard
                            grooveAndFillCard
                            partMuteCard
                        }
                        .frame(width: min(320, availableWidth * 0.46))
                    }
                } else {
                    // Compact / narrow AUv3 stack
                    VStack(spacing: 12) {
                        genreGridCard
                        drummerSelectorCard
                        xyAndActionsCard
                        macrosCard
                        patternGridCard
                        grooveAndFillCard
                        partMuteCard
                    }
                }
            }
            .padding(12)
        }
        .background(DrumXYTheme.background)
    }

    // MARK: - Column 1A: All 13 Genres in a Scannable 2-Column Grid (Zero Horizontal Scroll!)
    private var genreGridCard: some View {
        let cols = [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)]
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeaderLabel("Genre", trailing: "\(DrumGenre.allCases.count) styles")

            LazyVGrid(columns: cols, spacing: 6) {
                ForEach(DrumGenre.allCases) { genre in
                    let selected = (vm.activeSlot.genre == genre)
                    Button {
                        vm.selectGenre(genre)
                    } label: {
                        HStack(spacing: 5) {
                            Text(genre.rawValue)
                                .font(.system(size: 12, weight: selected ? .semibold : .medium))
                                .foregroundColor(selected ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurface)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Spacer(minLength: 0)
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundColor(DrumXYTheme.primary)
                            }
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(selected ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainerHigh)
                        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusSmall))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    // MARK: - Column 1B: 3 Drummers with Acoustic Personality Trait Chips
    private var drummerSelectorCard: some View {
        let drummers = vm.activeSlot.genre.drummers
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeaderLabel("Drummer", trailing: vm.activeSlot.genre.rawValue)

            VStack(spacing: 7) {
                ForEach(drummers) { drummer in
                    let selected = (vm.activeSlot.drummerId == drummer.id)
                    let traits = drummerTraitTags(drummer)
                    Button {
                        vm.selectDrummer(drummer)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Text(drummer.name)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(selected ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurface)
                                    .lineLimit(1)
                                Spacer()
                                Text(drummer.roleTitle)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(selected ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                                    .lineLimit(1)
                            }

                            if selected {
                                Text(drummer.bio)
                                    .font(.system(size: 11))
                                    .foregroundColor(DrumXYTheme.onPrimaryContainer.opacity(0.85))
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            HStack(spacing: 5) {
                                ForEach(traits, id: \.self) { tag in
                                    Text(tag)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundColor(selected ? DrumXYTheme.onPrimary : DrumXYTheme.onSurfaceVariant)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(selected ? DrumXYTheme.primary : DrumXYTheme.surfaceContainerHighest)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(11)
                        .background(selected ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainerHigh)
                        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusMedium))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    private func drummerTraitTags(_ drummer: DrummerProfile) -> [String] {
        var tags: [String] = []
        let t = drummer.traits
        if drummer.genre.isElectronicLeaning {
            tags.append("Tight Grid")
        } else if t.timingBiasMs > 2.0 {
            tags.append("Laid Back")
        } else if t.timingBiasMs < -1.5 {
            tags.append("Pushed")
        } else {
            tags.append("Pocket")
        }
        if t.ghostAffinity > 0.55 { tags.append("Ghost Notes") }
        else if t.doubleKickAffinity > 0.55 { tags.append("Busy Feet") }
        if t.hatOpenness > 0.55 { tags.append("Open Hats") }
        else if t.ridePreference > 0.55 { tags.append("Ride Lead") }
        return Array(tags.prefix(3))
    }

    // MARK: - Column 2A: All 15 Patterns in a 3x5 Visual Dashboard Tile Grid (No Scrolling!)
    private var patternGridCard: some View {
        let patterns = (vm.patternBankTab == .genre) ? vm.availableGenrePatterns : vm.availableDrummerPatterns
        let cols = [
            GridItem(.flexible(), spacing: 7),
            GridItem(.flexible(), spacing: 7),
            GridItem(.flexible(), spacing: 7)
        ]

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                SectionHeaderLabel("Patterns", trailing: vm.activeSlot.kickSnareLocked ? "K/S Locked" : nil)
            }

            // Bold Material 3 Expressive Segmented Control (Genre 15 | Drummer 15)
            HStack(spacing: 3) {
                ForEach(PatternBankTab.allCases) { tab in
                    let active = (vm.patternBankTab == tab)
                    Button {
                        vm.patternBankTab = tab
                    } label: {
                        Text(tab == .genre ? "\(vm.activeSlot.genre.rawValue) (15)" : "\(vm.currentDrummer.name) (15)")
                            .font(.system(size: 12, weight: active ? .semibold : .medium))
                            .foregroundColor(active ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                            .background(active ? DrumXYTheme.primaryContainer : Color.clear)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(DrumXYTheme.surfaceContainerHigh)
            .clipShape(Capsule())

            // 3x5 Visual Pattern Tiles (every pattern shows its name + live groove silhouette!)
            LazyVGrid(columns: cols, spacing: 7) {
                ForEach(patterns) { pat in
                    let selected = (vm.activeSlot.patternId == pat.id)
                    Button {
                        vm.selectPattern(pat)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 4) {
                                Text(pat.name)
                                    .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                                    .foregroundColor(selected ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurface)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.82)
                                Spacer(minLength: 0)
                            }

                            // Mini 16-step groove silhouette (Snare top row, Kick bottom row)
                            PatternSilhouetteBar(pattern: pat, selected: selected)
                                .frame(height: 11)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(selected ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainerHigh)
                        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusSmall))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    // MARK: - Column 2B: Groove & Fill Instant 1-Tap Material 3 Dropdown Grid
    private var grooveAndFillCard: some View {
        let s = vm.activeSlot
        let cols = [
            GridItem(.flexible(), spacing: 7),
            GridItem(.flexible(), spacing: 7),
            GridItem(.flexible(), spacing: 7)
        ]

        return VStack(alignment: .leading, spacing: 10) {
            SectionHeaderLabel("Groove & Fill")

            LazyVGrid(columns: cols, spacing: 7) {
                M3MenuTrigger(
                    title: "Time Feel",
                    options: {
                        TimeFeelMode.allCases.map { mode in
                            M3MenuOption(title: timeFeelFullName(mode), isSelected: s.timeFeel == mode) {
                                vm.setTimeFeel(mode)
                            }
                        }
                    }
                ) {
                    dropdownTile(prefix: "Time", value: s.timeFeel.rawValue, modified: s.timeFeel != .normal)
                }

                M3MenuTrigger(
                    title: "Lead Hand",
                    options: {
                        LeadHandOverride.allCases.map { lead in
                            M3MenuOption(title: lead.rawValue, isSelected: s.leadHand == lead) {
                                vm.setLeadHand(lead)
                            }
                        }
                    }
                ) {
                    dropdownTile(prefix: "Lead", value: s.leadHand.rawValue, modified: s.leadHand != .auto)
                }

                M3MenuTrigger(
                    title: "Lead Rate",
                    options: {
                        HandSubdivisionOverride.allCases.map { rate in
                            M3MenuOption(title: rate.rawValue, isSelected: s.handRate == rate) {
                                vm.setHandRate(rate)
                            }
                        }
                    }
                ) {
                    dropdownTile(prefix: "Rate", value: s.handRate.rawValue, modified: s.handRate != .auto)
                }

                M3MenuTrigger(
                    title: "Fill Style",
                    options: {
                        FillCharacterOverride.allCases.map { ft in
                            M3MenuOption(title: ft.rawValue, isSelected: s.fillType == ft) {
                                vm.setFillType(ft)
                            }
                        }
                    }
                ) {
                    dropdownTile(prefix: "Fill", value: s.fillType.rawValue, modified: s.fillType != .auto)
                }

                M3MenuTrigger(
                    title: "Crash Placement",
                    options: {
                        CrashPlacementMode.allCases.map { cp in
                            M3MenuOption(title: cp.rawValue, isSelected: s.crashPlacement == cp) {
                                vm.setCrashPlacement(cp)
                            }
                        }
                    }
                ) {
                    dropdownTile(prefix: "Crash", value: s.crashPlacement.rawValue, modified: s.crashPlacement != .auto)
                }

                Button {
                    vm.toggleFlams()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: s.flamsEnabled ? "checkmark" : "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(s.flamsEnabled ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
                        Text("Flams")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(s.flamsEnabled ? DrumXYTheme.onSecondaryContainer : DrumXYTheme.onSurfaceMuted)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 11)
                    .frame(height: 34)
                    .background(s.flamsEnabled ? DrumXYTheme.secondaryContainer : DrumXYTheme.surfaceContainerHigh)
                    .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusSmall))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    private func dropdownTile(prefix: String, value: String, modified: Bool) -> some View {
        HStack(spacing: 4) {
            Text(prefix)
                .font(.system(size: 11, weight: .regular))
                .foregroundColor(modified ? DrumXYTheme.onPrimaryContainer.opacity(0.8) : DrumXYTheme.onSurfaceMuted)
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(modified ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurface)
                .lineLimit(1)
            Spacer(minLength: 2)
            Image(systemName: "chevron.down")
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(modified ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(modified ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainerHigh)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusSmall))
    }

    private func timeFeelFullName(_ mode: TimeFeelMode) -> String {
        switch mode {
        case .halfTime: return "½× Half-Time"
        case .normal: return "1× Normal"
        case .doubleTime: return "2× Double-Time"
        }
    }

    // MARK: - Column 2C: Kit Parts Mute / Solo Grid
    private var partMuteCard: some View {
        let isPercGenre = (vm.activeSlot.genre == .percussion)
        let activeCustoms = DrumPartID.customParts.filter { part in
            let cfg = vm.kitMap.config(for: part)
            return cfg.enabled && (cfg.customGroove != .off || (isPercGenre && cfg.smartPercussionRole != nil))
        }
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

        let cols = [
            GridItem(.flexible(), spacing: 6),
            GridItem(.flexible(), spacing: 6),
            GridItem(.flexible(), spacing: 6),
            GridItem(.flexible(), spacing: 6)
        ]

        return VStack(alignment: .leading, spacing: 10) {
            SectionHeaderLabel("Kit Parts", trailing: "Tap mute · Hold solo")

            LazyVGrid(columns: cols, spacing: 6) {
                ForEach(groups, id: \.0) { group, label in
                    let muted = vm.activeSlot.mutedGroups.contains(group)
                    let hitActive = isGroupHit(group)

                    Button {
                        vm.togglePartGroupMute(group)
                    } label: {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(muted ? DrumXYTheme.onSurfaceMuted.opacity(0.4) : (hitActive ? DrumXYTheme.onPrimary : DrumXYTheme.primary))
                                .frame(width: 6, height: 6)
                            Text(label)
                                .font(.system(size: 11.5, weight: muted ? .regular : .semibold))
                                .foregroundColor(muted ? DrumXYTheme.onSurfaceMuted : (hitActive ? DrumXYTheme.onPrimary : DrumXYTheme.onSecondaryContainer))
                                .strikethrough(muted, color: DrumXYTheme.onSurfaceMuted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 9)
                        .frame(height: 32)
                        .background(muted ? DrumXYTheme.surfaceBar : (hitActive ? DrumXYTheme.primary : DrumXYTheme.secondaryContainer))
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
        .padding(14)
        .background(DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    // MARK: - Column 3A: XY Performance Pad + Regenerate / Lock K/S / Reset
    private var xyAndActionsCard: some View {
        let def = vm.currentPattern.defaultMacros
        let ksLocked = vm.activeSlot.kickSnareLocked

        return VStack(alignment: .leading, spacing: 11) {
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
            .frame(height: isDashboardWide ? 216 : 192)

            // Primary Regenerate Pill + Variant Badge
            HStack(spacing: 8) {
                Button {
                    vm.regeneratePatternVariant()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Regenerate")
                            .font(.system(size: 12.5, weight: .semibold))
                        if vm.activeSlot.variantCounter > 0 {
                            Text("v\(vm.activeSlot.variantCounter)")
                                .font(.system(size: 11, weight: .bold).monospacedDigit())
                                .foregroundColor(DrumXYTheme.onPrimaryContainer)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(DrumXYTheme.primaryContainer)
                                .clipShape(Capsule())
                        }
                    }
                    .foregroundColor(DrumXYTheme.onPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(DrumXYTheme.primary)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                if vm.activeSlot.variantCounter > 0 {
                    Button {
                        vm.clearPatternVariant()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(DrumXYTheme.onSurfaceVariant)
                            .frame(width: 36, height: 36)
                            .background(DrumXYTheme.surfaceContainerHigh)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Restore Original Pattern")
                }
            }

            // Secondary row: Lock K/S Hybridizer + Reset All to Pattern Default
            HStack(spacing: 8) {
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
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(ksLocked ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainerHigh)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    vm.resetAllMacrosToPatternDefault()
                } label: {
                    Text("Reset")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .padding(.horizontal, 16)
                        .frame(height: 34)
                        .background(DrumXYTheme.surfaceContainerHigh)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            if ksLocked, let source = vm.activeSlot.lockedKickSnareSourceName {
                HStack(spacing: 5) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10))
                        .foregroundColor(DrumXYTheme.primary)
                    Text("K/S from \(source)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .lineLimit(1)
                }
            }
        }
        .padding(14)
        .background(DrumXYTheme.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
    }

    // MARK: - Column 3B: 5 Rotary Macros Card
    private var macrosCard: some View {
        let def = vm.currentPattern.defaultMacros
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeaderLabel("Macros", trailing: "2× tap reset")

            VStack(spacing: 14) {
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
            .padding(.vertical, 4)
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

/// Compact 16-step rhythm silhouette inside each pattern dashboard tile (Snare top row, Kick bottom row).
private struct PatternSilhouetteBar: View {
    let pattern: DrumPatternDefinition
    let selected: Bool

    var body: some View {
        Canvas { ctx, size in
            let cols = 16
            let colW = size.width / CGFloat(cols)
            let dotW = max(2.0, colW - 2.0)
            let rowH = (size.height - 2.0) * 0.5

            for i in 0..<cols {
                let x = CGFloat(i) * colW + (colW - dotW) * 0.5
                let sLvl = i < pattern.snareSteps.count ? pattern.snareSteps[i] : 0
                let kLvl = i < pattern.kickSteps.count ? pattern.kickSteps[i] : 0

                if sLvl > 0 {
                    let c = selected
                        ? DrumXYTheme.primary.opacity(sLvl == 1 ? 0.5 : 1.0)
                        : DrumXYTheme.primary.opacity(sLvl == 1 ? 0.4 : 0.9)
                    ctx.fill(Path(roundedRect: CGRect(x: x, y: 0, width: dotW, height: rowH), cornerRadius: 1.5), with: .color(c))
                }
                if kLvl > 0 {
                    let c = selected
                        ? DrumXYTheme.onPrimaryContainer.opacity(kLvl == 1 ? 0.5 : 1.0)
                        : DrumXYTheme.accentViolet.opacity(kLvl == 1 ? 0.45 : 0.95)
                    ctx.fill(Path(roundedRect: CGRect(x: x, y: rowH + 2.0, width: dotW, height: rowH), cornerRadius: 1.5), with: .color(c))
                }
            }
        }
    }
}
