import SwiftUI

/// Material 3 Dark Kit Map page for Klevgrand OneShot (Requirements 7, 8, 15):
/// Grouped single-surface list for 10 base kit parts + 5 custom slots (no card-per-row border soup),
/// live piano audition & assign dock, Min/Max Velocity bounds, Part Volume, and Save/Load Kit Maps.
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
            kitMapToolbar

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 14) {
                    // Base Kit Parts (10) grouped in a single Material 3 surface container
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderLabel("Base Kit Parts", trailing: "Min / Max Velocity · Part Volume")
                            .padding(.horizontal, 4)

                        VStack(spacing: 0) {
                            ForEach(Array(DrumPartID.baseParts.enumerated()), id: \.element.id) { idx, part in
                                kitPartRow(part: part)
                                if idx + 1 < DrumPartID.baseParts.count {
                                    Rectangle()
                                        .fill(DrumXYTheme.outlineVariant)
                                        .frame(height: 1)
                                        .padding(.leading, 48)
                                }
                            }
                        }
                        .background(DrumXYTheme.surfaceContainerLow)
                        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
                    }

                    // Free Custom Slots (5) grouped in a single Material 3 surface container
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderLabel("Custom Percussion Slots", trailing: "Name · Groove · Note")
                            .padding(.horizontal, 4)

                        VStack(spacing: 0) {
                            ForEach(Array(DrumPartID.customParts.enumerated()), id: \.element.id) { idx, part in
                                kitPartRow(part: part)
                                if idx + 1 < DrumPartID.customParts.count {
                                    Rectangle()
                                        .fill(DrumXYTheme.outlineVariant)
                                        .frame(height: 1)
                                        .padding(.leading, 48)
                                }
                            }
                        }
                        .background(DrumXYTheme.surfaceContainerLow)
                        .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusLarge))
                    }
                }
                .padding(12)
            }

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
            M3MenuTrigger(
                title: "Select Kit Map",
                options: {
                    let factory = KitMap.factoryKitMaps.map { map in
                        M3MenuOption(id: "factory_\(map.id)", title: map.name, subtitle: "Factory", isSelected: vm.kitMap.name == map.name) {
                            vm.applyKitMap(map)
                        }
                    }
                    let user = vm.userKitMaps.map { map in
                        M3MenuOption(id: "user_\(map.id)", title: map.name, subtitle: "Saved", isSelected: vm.kitMap.name == map.name) {
                            vm.applyKitMap(map)
                        }
                    }
                    return user + factory
                }
            ) {
                HStack(spacing: 6) {
                    Text("Kit Map")
                        .font(.system(size: 11.5))
                        .foregroundColor(DrumXYTheme.onSurfaceMuted)
                    Text(vm.kitMap.name)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(DrumXYTheme.onSurface)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(DrumXYTheme.primary)
                }
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(DrumXYTheme.surfaceContainer)
                .clipShape(Capsule())
            }

            Button {
                newKitName = vm.kitMap.name
                showSaveKitAlert = true
            } label: {
                Text("Save Map")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(DrumXYTheme.onSecondaryContainer)
                    .padding(.horizontal, 13)
                    .frame(height: 32)
                    .background(DrumXYTheme.secondaryContainer)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            M3MenuTrigger(
                title: "MIDI Channel",
                options: {
                    (0..<16).map { ch in
                        M3MenuOption(id: "ch_\(ch)", title: "MIDI Channel \(ch + 1)", isSelected: vm.kitMap.midiChannel == ch) {
                            vm.updateKitMapSettings { $0.midiChannel = ch }
                        }
                    }
                }
            ) {
                Text("Ch \(vm.kitMap.midiChannel + 1)")
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundColor(DrumXYTheme.onSurfaceVariant)
                    .padding(.horizontal, 11)
                    .frame(height: 32)
                    .background(DrumXYTheme.surfaceContainer)
                    .clipShape(Capsule())
            }

            Button {
                vm.updateKitMapSettings { $0.middleCIsC3.toggle() }
            } label: {
                Text(vm.kitMap.middleCIsC3 ? "Middle C = C3" : "Middle C = C4")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(DrumXYTheme.onSurfaceVariant)
                    .padding(.horizontal, 11)
                    .frame(height: 32)
                    .background(DrumXYTheme.surfaceContainer)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(DrumXYTheme.surfaceBar)
        .overlay(
            Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1),
            alignment: .bottom
        )
    }

    // MARK: - Single Grouped Kit Part Row
    private func kitPartRow(part: DrumPartID) -> some View {
        let cfg = vm.kitMap.config(for: part)
        let selected = (vm.selectedKitPart == part)

        return HStack(spacing: 10) {
            // Enable checkbox
            Button {
                var updated = cfg
                updated.enabled.toggle()
                vm.updateKitPart(updated)
            } label: {
                Image(systemName: cfg.enabled ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16))
                    .foregroundColor(cfg.enabled ? DrumXYTheme.primary : DrumXYTheme.onSurfaceMuted)
            }
            .buttonStyle(.plain)

            // Audition play pill
            Button {
                vm.selectedKitPart = part
                vm.auditionPart(part)
            } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 10))
                    .foregroundColor(selected ? DrumXYTheme.onPrimary : DrumXYTheme.onSurface)
                    .frame(width: 28, height: 28)
                    .background(selected ? DrumXYTheme.primary : DrumXYTheme.surfaceContainerHigh)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            // Part Name (editable TextField for the 5 Custom slots)
            if part.isCustom {
                TextField("Custom slot (e.g. Conga)", text: Binding(
                    get: { cfg.customName },
                    set: { newVal in
                        var updated = cfg
                        updated.customName = newVal
                        vm.updateKitPart(updated)
                    }
                ))
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(DrumXYTheme.onSurface)
                .padding(.horizontal, 10)
                .frame(width: 126, height: 30)
                .background(DrumXYTheme.surfaceContainerHigh)
                .clipShape(RoundedRectangle(cornerRadius: DrumXYTheme.radiusSmall))

                M3MenuTrigger(
                    title: "Custom Groove",
                    options: {
                        CustomPartGrooveMode.allCases.map { mode in
                            M3MenuOption(title: mode.rawValue, isSelected: cfg.customGroove == mode) {
                                var updated = cfg
                                updated.customGroove = mode
                                if mode != .off { updated.enabled = true }
                                vm.updateKitPart(updated)
                            }
                        }
                    }
                ) {
                    HStack(spacing: 4) {
                        Text(cfg.customGroove.rawValue)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(cfg.customGroove == .off ? DrumXYTheme.onSurfaceMuted : DrumXYTheme.onPrimaryContainer)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundColor(cfg.customGroove == .off ? DrumXYTheme.onSurfaceMuted : DrumXYTheme.primary)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(cfg.customGroove == .off ? DrumXYTheme.surfaceContainerHigh : DrumXYTheme.primaryContainer)
                    .clipShape(Capsule())
                }
            } else {
                Text(cfg.displayName)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(cfg.enabled ? DrumXYTheme.onSurface : DrumXYTheme.onSurfaceMuted)
                    .frame(width: 132, alignment: .leading)
            }

            // MIDI Note Stepper pill
            HStack(spacing: 2) {
                Button {
                    var updated = cfg
                    updated.midiNote = max(0, cfg.midiNote - 1)
                    vm.selectedKitPart = part
                    vm.updateKitPart(updated)
                    vm.auditionPart(part)
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .frame(width: 24, height: 26)
                }
                .buttonStyle(.plain)

                Text("\(vm.kitMap.noteName(for: cfg.midiNote)) · \(cfg.midiNote)")
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .foregroundColor(selected ? DrumXYTheme.primary : DrumXYTheme.onSurface)
                    .frame(width: 70, alignment: .center)

                Button {
                    var updated = cfg
                    updated.midiNote = min(127, cfg.midiNote + 1)
                    vm.selectedKitPart = part
                    vm.updateKitPart(updated)
                    vm.auditionPart(part)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                        .frame(width: 24, height: 26)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 4)
            .background(DrumXYTheme.surfaceContainerHigh)
            .clipShape(Capsule())

            Spacer(minLength: 6)

            // Min Velocity, Max Velocity, Part Volume sliders
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Min \(cfg.minVelocity)")
                        .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                    Slider(value: Binding(
                        get: { Double(cfg.minVelocity) },
                        set: { v in
                            var updated = cfg
                            updated.minVelocity = min(updated.maxVelocity, max(1, Int(v.rounded())))
                            vm.updateKitPart(updated)
                        }
                    ), in: 1...127)
                    .tint(DrumXYTheme.accentViolet)
                    .frame(width: 74)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Max \(cfg.maxVelocity)")
                        .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                        .foregroundColor(DrumXYTheme.onSurfaceVariant)
                    Slider(value: Binding(
                        get: { Double(cfg.maxVelocity) },
                        set: { v in
                            var updated = cfg
                            updated.maxVelocity = max(updated.minVelocity, min(127, Int(v.rounded())))
                            vm.updateKitPart(updated)
                        }
                    ), in: 1...127)
                    .tint(DrumXYTheme.primary)
                    .frame(width: 74)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Vol \(Int((cfg.volume * 100.0).rounded()))%")
                        .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                        .foregroundColor(abs(cfg.volume - 1.0) > 0.02 ? DrumXYTheme.primary : DrumXYTheme.onSurfaceVariant)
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
                    .tint(DrumXYTheme.primary)
                    .frame(width: 86)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(selected ? DrumXYTheme.secondaryContainer.opacity(0.65) : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture {
            vm.selectedKitPart = part
        }
    }

    // MARK: - Bottom Piano Audition & Assign Dock
    private var pianoAuditionDock: some View {
        let cfg = selectedConfig
        return VStack(spacing: 8) {
            HStack(spacing: 10) {
                Text("Audition Keyboard")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(DrumXYTheme.onSurface)

                Text("\(cfg.displayName) · \(vm.kitMap.noteName(for: cfg.midiNote)) (\(cfg.midiNote))")
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundColor(DrumXYTheme.primary)

                Spacer()

                Button {
                    tapAssignsKey.toggle()
                } label: {
                    Text(tapAssignsKey ? "Tap: Audition & Assign" : "Tap: Audition Only")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(tapAssignsKey ? DrumXYTheme.onPrimaryContainer : DrumXYTheme.onSurfaceVariant)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(tapAssignsKey ? DrumXYTheme.primaryContainer : DrumXYTheme.surfaceContainerHigh)
                        .clipShape(Capsule())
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
        .padding(12)
        .background(DrumXYTheme.surfaceBar)
        .overlay(
            Rectangle().fill(DrumXYTheme.outlineVariant).frame(height: 1),
            alignment: .top
        )
    }
}
