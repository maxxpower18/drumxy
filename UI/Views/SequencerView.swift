import SwiftUI

/// Full 32-step (2-bar) visual Sequencer representation with direct Kick & Snare ONLY drawing (Requirement 4).
public struct SequencerView: View {
    @ObservedObject public var vm: DrumXYViewModel
    @State private var brushLevel: Int = 3 // 3=Accent, 2=Normal, 1=Ghost, 0=Erase

    public init(vm: DrumXYViewModel) {
        self.vm = vm
    }

    private var lanes: [(DrumPartGroup, String, Bool)] {
        var base: [(DrumPartGroup, String, Bool)] = [
            (.crash, "CRASH", false),
            (.ride,  "RIDE",  false),
            (.hats,  "HATS",  false),
            (.toms,  "TOMS",  false),
            (.snare, "SNARE", true),
            (.kick,  "KICK",  true)
        ]
        for customPart in [DrumPartID.custom1, .custom2, .custom3, .custom4, .custom5] {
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
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(vm.activeSlot.name.uppercased()) · \(vm.currentPattern.name)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(DrumXYTheme.textPrimary)
                        Text("Tap or drag in KICK & SNARE lanes to draw your own pattern. All other parts follow the drummer.")
                            .font(.system(size: 10))
                            .foregroundColor(DrumXYTheme.textSecondary)
                    }

                    Spacer()

                    // Brush intensity selector for drag-drawing Kick & Snare
                    HStack(spacing: 2) {
                        brushPill("ACC", level: 3)
                        brushPill("MED", level: 2)
                        brushPill("GHT", level: 1)
                        brushPill("ERS", level: 0)
                    }
                    .padding(2)
                    .background(DrumXYTheme.background)
                    .overlay(
                        RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                            .stroke(DrumXYTheme.hairline, lineWidth: 1)
                    )
                    .cornerRadius(DrumXYTheme.cornerSmall)

                    // Regenerate other parts (Hats/Toms/Ghosts) while keeping custom Kick/Snare locked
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

                    if vm.activeSlot.customKS.kickEnabled || vm.activeSlot.customKS.snareEnabled {
                        Button {
                            vm.clearCustomKickSnare()
                        } label: {
                            Text("FOLLOW DRUMMER")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(DrumXYTheme.textPrimary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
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
                .padding(10)
                .background(DrumXYTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerMedium)
                        .stroke(DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerMedium)

                // 32-Step Matrix Card
                VStack(spacing: 6) {
                    // Bar & Beat Ruler
                    HStack(spacing: 6) {
                        Text("PART")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(DrumXYTheme.textMuted)
                            .frame(width: 92, alignment: .leading)

                        HStack(spacing: 2) {
                            ForEach(0..<32, id: \.self) { step in
                                let isPlayhead = vm.isPlaying && vm.currentStep == step
                                let label: String = {
                                    if step == 0 { return "1.1" }
                                    if step == 4 { return "1.2" }
                                    if step == 8 { return "1.3" }
                                    if step == 12 { return "1.4" }
                                    if step == 16 { return "2.1" }
                                    if step == 20 { return "2.2" }
                                    if step == 24 { return "2.3" }
                                    if step == 28 { return "2.4" }
                                    return ""
                                }()
                                Text(label)
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(isPlayhead ? DrumXYTheme.purpleBright : (step % 16 == 0 ? DrumXYTheme.textPrimary : DrumXYTheme.textMuted))
                                    .frame(maxWidth: .infinity)
                            }
                        }
                    }

                    Rectangle().fill(DrumXYTheme.hairline).frame(height: 1)

                    // Lanes
                    ForEach(lanes, id: \.0) { group, label, editable in
                        sequencerLaneRow(group: group, label: label, editable: editable)
                    }
                }
                .padding(10)
                .background(DrumXYTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerMedium)
                        .stroke(DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerMedium)

                // Legend footer
                HStack(spacing: 14) {
                    legendDot(color: DrumXYTheme.purpleBright, text: "Accent / Custom K&S")
                    legendDot(color: DrumXYTheme.purple, text: "Drummer Auto Hit")
                    legendDot(color: Color.white, text: "Open Hat")
                    Spacer()
                    Text("32 STEPS · 2 BARS (16TH GRID)")
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundColor(DrumXYTheme.textMuted)
                }
                .padding(.horizontal, 4)
            }
            .padding(10)
        }
        .background(DrumXYTheme.background)
    }

    private func sequencerLaneRow(group: DrumPartGroup, label: String, editable: Bool) -> some View {
        let muted = vm.activeSlot.mutedGroups.contains(group)
        let steps = vm.previewGrid.lanes[group] ?? Array(repeating: 0, count: 32)
        let isCustomLocked: Bool = (group == .kick && vm.activeSlot.customKS.kickEnabled)
            || (group == .snare && vm.activeSlot.customKS.snareEnabled)

        return HStack(spacing: 6) {
            // Left lane header (mute + editable/custom badge)
            HStack(spacing: 5) {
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
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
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
            }
            .frame(width: 92, alignment: .leading)

            // 32-step cells (drag-paintable on Kick & Snare ONLY)
            GeometryReader { geo in
                let cellWidth = geo.size.width / 32.0
                HStack(spacing: 2) {
                    ForEach(0..<32, id: \.self) { step in
                        let vel = steps[step]
                        let isPlayhead = vm.isPlaying && vm.currentStep == step
                        let isBeat = (step % 4 == 0)
                        let isBar2Start = (step == 16)
                        let isOpenHat = (group == .hats) && vm.previewGrid.hatOpenSteps.contains(step)

                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(isPlayhead ? DrumXYTheme.purpleTint : (isBeat ? DrumXYTheme.surfaceElevated : DrumXYTheme.background))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 2)
                                        .stroke(isBar2Start ? DrumXYTheme.hairlineStrong : (editable ? DrumXYTheme.hairline : DrumXYTheme.hairline.opacity(0.45)),
                                                lineWidth: isBar2Start ? 1.2 : 0.7)
                                )

                            if vel > 0 && !muted {
                                let frac = max(0.22, min(1.0, CGFloat(vel) / 127.0))
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(editable ? DrumXYTheme.purpleBright : DrumXYTheme.purple)
                                    .frame(height: max(6, (editable ? 34 : 24) * frac))
                                    .padding(2)
                            }

                            if isOpenHat && vel > 0 && !muted {
                                Circle()
                                    .stroke(Color.white, lineWidth: 1)
                                    .frame(width: 4, height: 4)
                                    .offset(y: -16)
                            }
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard editable else { return }
                            let idx = max(0, min(31, Int(value.location.x / max(1, cellWidth))))
                            if value.translation.width == 0 && value.translation.height == 0 {
                                // Single tap cycles intensity naturally
                                if group == .kick { vm.cycleCustomKickStep(idx) }
                                else if group == .snare { vm.cycleCustomSnareStep(idx) }
                            } else {
                                // Dragging paints using selected brush level
                                if group == .kick { vm.setCustomKickStep(idx, level: brushLevel) }
                                else if group == .snare { vm.setCustomSnareStep(idx, level: brushLevel) }
                            }
                        }
                )
            }
            .frame(height: editable ? 38 : 26)
        }
    }

    private func brushPill(_ title: String, level: Int) -> some View {
        let active = (brushLevel == level)
        return Button {
            brushLevel = level
        } label: {
            Text(title)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundColor(active ? .white : DrumXYTheme.textMuted)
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
