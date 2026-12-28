import SwiftUI

/// Kit Map page for Klevgrand OneShot (Requirements 7, 8, 15):
/// Essential kit parts + 5 renameable Custom blank slots, piano key audition & assignment,
/// Min/Max Velocity bounds, Part Volume (0-200%), and Save/Load Kit Maps.
public struct KitMapView: View {
    @ObservedObject public var vm: DrumXYViewModel
    @State private var tapAssignsKey: Bool = true
    @State private var showSaveKitAlert: Bool = false
    @State private var newKitName: String = ""

    public init(vm: DrumXYViewModel) {
        self.vm = vm
    }

    private var selectedConfig: KitPartConfig {
        vm.kitMap.config(for: vm.selectedKitPart)
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Top Kit Map Controls Bar
            kitMapToolbar

            // Scrollable Essential Kit Parts + 5 Custom Blank Slots
            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 8) {
                    SectionHeaderLabel("Essential Kit Parts (Klevgrand OneShot)", trailing: "MIN / MAX VEL · PART VOL")
                        .padding(.horizontal, 2)

                    VStack(spacing: 4) {
                        ForEach(DrumPartID.allCases.filter { !$0.isCustom }) { part in
                            kitPartRow(part: part)
                        }
                    }

                    SectionHeaderLabel("Custom Assignable Slots (5)", trailing: "NAME · NOTE · GROOVE")
                        .padding(.top, 8)
                        .padding(.horizontal, 2)

                    VStack(spacing: 4) {
                        ForEach(DrumPartID.allCases.filter { $0.isCustom }) { part in
                            kitPartRow(part: part)
                        }
                    }
                }
                .padding(10)
            }

            // Pinned Audition & Mapping Piano Keyboard Strip
            pianoAuditionDock
        }
        .background(DrumXYTheme.background)
        .alert("Save Kit Map", isPresented: $showSaveKitAlert) {
            TextField("Kit Map name (e.g. OneShot Rock)", text: $newKitName)
            Button("Save") {
                vm.saveCurrentKitMap(named: newKitName)
                newKitName = ""
            }
            Button("Cancel", role: .cancel) {
                newKitName = ""
            }
        }
    }

    // MARK: - Top Toolbar
    private var kitMapToolbar: some View {
        HStack(spacing: 8) {
            Menu {
                Section("Factory OneShot Maps") {
                    ForEach(KitMap.factoryKitMaps) { map in
                        Button(map.name) { vm.applyKitMap(map) }
                    }
                }
                if !vm.userKitMaps.isEmpty {
                    Section("Saved Kit Maps") {
                        ForEach(vm.userKitMaps) { map in
                            Button(map.name) { vm.applyKitMap(map) }
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text("KIT MAP:")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(DrumXYTheme.textMuted)
                    Text(vm.kitMap.name)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(DrumXYTheme.textPrimary)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundColor(DrumXYTheme.purpleBright)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(DrumXYTheme.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                        .stroke(DrumXYTheme.hairline, lineWidth: 1)
                )
                .cornerRadius(DrumXYTheme.cornerSmall)
            }

            Button {
                newKitName = vm.kitMap.name
                showSaveKitAlert = true
            } label: {
                Text("SAVE MAP")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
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

            Spacer()

            // MIDI Channel selector
            Menu {
                ForEach(0..<16, id: \.self) { ch in
                    Button("MIDI Ch \(ch + 1)") {
                        vm.updateKitMapSettings { $0.midiChannel = ch }
                    }
                }
            } label: {
                Text("CH \(vm.kitMap.midiChannel + 1)")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(DrumXYTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(DrumXYTheme.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                            .stroke(DrumXYTheme.hairline, lineWidth: 1)
                    )
                    .cornerRadius(DrumXYTheme.cornerSmall)
            }

            // Middle C octave display toggle (C3 vs C4 so piano labels match OneShot/REM DAW)
            Button {
                vm.updateKitMapSettings { $0.middleCIsC3.toggle() }
            } label: {
                Text(vm.kitMap.middleCIsC3 ? "MID C = C3" : "MID C = C4")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(DrumXYTheme.textSecondary)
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
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(DrumXYTheme.surfaceSubtle)
        .overlay(
            Rectangle().fill(DrumXYTheme.hairline).frame(height: 1),
            alignment: .bottom
        )
    }

    // MARK: - Single Kit Part Row
    private func kitPartRow(part: DrumPartID) -> some View {
        let cfg = vm.kitMap.config(for: part)
        let selected = (vm.selectedKitPart == part)

        return VStack(spacing: 6) {
            HStack(spacing: 8) {
                // Enable/Mute toggle
                Button {
                    var updated = cfg
                    updated.enabled.toggle()
                    vm.updateKitPart(updated)
                } label: {
                    Image(systemName: cfg.enabled ? "checkmark.square.fill" : "square")
                        .font(.system(size: 13))
                        .foregroundColor(cfg.enabled ? DrumXYTheme.purpleBright : DrumXYTheme.textMuted)
                }
                .buttonStyle(.plain)

                // Audition button (fires MIDI live to OneShot!)
                Button {
                    vm.selectedKitPart = part
                    vm.auditionPart(part)
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 9))
                        .foregroundColor(.white)
                        .frame(width: 24, height: 24)
                        .background(selected ? DrumXYTheme.purple : DrumXYTheme.surfaceElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                                .stroke(selected ? DrumXYTheme.purpleBright : DrumXYTheme.hairline, lineWidth: 1)
                        )
                        .cornerRadius(DrumXYTheme.cornerSmall)
                }
                .buttonStyle(.plain)

                // Part Name (editable TextField for the 5 Custom slots)
                if part.isCustom {
                    TextField("Custom Name (e.g. Conga)", text: Binding(
                        get: { cfg.customName },
                        set: { newVal in
                            var updated = cfg
                            updated.customName = newVal
                            vm.updateKitPart(updated)
                        }
                    ))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(DrumXYTheme.textPrimary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(DrumXYTheme.background)
                    .overlay(
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(DrumXYTheme.hairline, lineWidth: 1)
                    )
                    .frame(width: 118)

                    // Optional groove pattern mode for custom percussion slot
                    Menu {
                        ForEach(CustomPartGrooveMode.allCases) { mode in
                            Button(mode.rawValue) {
                                var updated = cfg
                                updated.customGroove = mode
                                if mode != .off { updated.enabled = true }
                                vm.updateKitPart(updated)
                            }
                        }
                    } label: {
                        Text(cfg.customGroove.rawValue.uppercased())
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(cfg.customGroove == .off ? DrumXYTheme.textMuted : DrumXYTheme.purpleBright)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 5)
                            .background(DrumXYTheme.background)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3)
                                    .stroke(DrumXYTheme.hairline, lineWidth: 1)
                            )
                    }
                } else {
                    Text(cfg.displayName)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(cfg.enabled ? DrumXYTheme.textPrimary : DrumXYTheme.textMuted)
                        .frame(width: 114, alignment: .leading)
                }

                // MIDI Note Stepper + Display
                HStack(spacing: 3) {
                    Button {
                        var updated = cfg
                        updated.midiNote = max(0, cfg.midiNote - 1)
                        vm.selectedKitPart = part
                        vm.updateKitPart(updated)
                        vm.auditionPart(part)
                    } label: {
                        Text("−")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(DrumXYTheme.textSecondary)
                            .frame(width: 20, height: 22)
                            .background(DrumXYTheme.background)
                            .cornerRadius(3)
                    }
                    .buttonStyle(.plain)

                    Text("\(vm.kitMap.noteName(for: cfg.midiNote)) (\(cfg.midiNote))")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(selected ? DrumXYTheme.purpleBright : DrumXYTheme.textPrimary)
                        .frame(width: 66, alignment: .center)

                    Button {
                        var updated = cfg
                        updated.midiNote = min(127, cfg.midiNote + 1)
                        vm.selectedKitPart = part
                        vm.updateKitPart(updated)
                        vm.auditionPart(part)
                    } label: {
                        Text("+")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(DrumXYTheme.textSecondary)
                            .frame(width: 20, height: 22)
                            .background(DrumXYTheme.background)
                            .cornerRadius(3)
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 4)

                // Min Velocity & Max Velocity controls
                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("MIN \(cfg.minVelocity)")
                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(DrumXYTheme.textSecondary)
                        Slider(value: Binding(
                            get: { Double(cfg.minVelocity) },
                            set: { v in
                                var updated = cfg
                                updated.minVelocity = min(updated.maxVelocity, max(1, Int(v.rounded())))
                                vm.updateKitPart(updated)
                            }
                        ), in: 1...127)
                        .tint(DrumXYTheme.purple)
                        .frame(width: 68)
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        Text("MAX \(cfg.maxVelocity)")
                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(DrumXYTheme.textSecondary)
                        Slider(value: Binding(
                            get: { Double(cfg.maxVelocity) },
                            set: { v in
                                var updated = cfg
                                updated.maxVelocity = max(updated.minVelocity, min(127, Int(v.rounded())))
                                vm.updateKitPart(updated)
                            }
                        ), in: 1...127)
                        .tint(DrumXYTheme.purpleBright)
                        .frame(width: 68)
                    }

                    // Part Volume (0% - 200%, double-tap label to reset to 100%)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("VOL \(Int((cfg.volume * 100.0).rounded()))%")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(abs(cfg.volume - 1.0) > 0.02 ? DrumXYTheme.purpleBright : DrumXYTheme.textSecondary)
                            .onTapGesture(count: 2) {
                                var updated = cfg
                                updated.volume = 1.0
                                vm.updateKitPart(updated)
                            }
                        Slider(value: Binding(
                            get: { cfg.volume },
                            set: { v in
                                var updated = cfg
                                updated.volume = v
                                vm.updateKitPart(updated)
                            }
                        ), in: 0.0...2.0)
                        .tint(DrumXYTheme.purpleBright)
                        .frame(width: 82)
                    }
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(selected ? DrumXYTheme.purpleTint : DrumXYTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: DrumXYTheme.cornerSmall)
                .stroke(selected ? DrumXYTheme.purple : DrumXYTheme.hairline, lineWidth: 1)
        )
        .cornerRadius(DrumXYTheme.cornerSmall)
        .contentShape(Rectangle())
        .onTapGesture {
            vm.selectedKitPart = part
        }
    }

    // MARK: - Bottom Piano Audition & Assign Dock
    private var pianoAuditionDock: some View {
        let cfg = selectedConfig
        return VStack(spacing: 6) {
            HStack(spacing: 8) {
                Text("AUDITION KEYBOARD")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .tracking(1.0)
                    .foregroundColor(DrumXYTheme.textSecondary)

                Text("SELECTED: \(cfg.displayName.uppercased()) → \(vm.kitMap.noteName(for: cfg.midiNote)) (\(cfg.midiNote))")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(DrumXYTheme.purpleBright)

                Spacer()

                Button {
                    tapAssignsKey.toggle()
                } label: {
                    Text(tapAssignsKey ? "KEY TAP: AUDITION + ASSIGN" : "KEY TAP: AUDITION ONLY")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(tapAssignsKey ? .white : DrumXYTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(tapAssignsKey ? DrumXYTheme.purple : DrumXYTheme.surfaceElevated)
                        .cornerRadius(3)
                }
                .buttonStyle(.plain)
            }

            PianoKeyboardView(
                assignedNote: cfg.midiNote,
                middleCIsC3: vm.kitMap.middleCIsC3,
                noteLabelProvider: { vm.kitMap.noteName(for: $0) },
                onKeyTapped: { note in
                    if tapAssignsKey {
                        var updated = cfg
                        updated.midiNote = note
                        vm.updateKitPart(updated)
                    }
                    let vel = Int(cfg.mappedVelocity(from: 108))
                    vm.auditionMIDINote(note, velocity: vel)
                }
            )
        }
        .padding(10)
        .background(DrumXYTheme.surfaceSubtle)
        .overlay(
            Rectangle().fill(DrumXYTheme.hairline).frame(height: 1),
            alignment: .top
        )
    }
}
