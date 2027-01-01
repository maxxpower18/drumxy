import Foundation
import Combine
import SwiftUI

public enum DrumXYPage: String, CaseIterable, Identifiable {
    case drummer = "Drummer"
    case sequencer = "Sequencer"
    case kitMap = "Kit Map"
    case song = "Song"

    public var id: String { rawValue }
}

public enum PatternBankTab: String, CaseIterable, Identifiable {
    case genre = "Genre (15)"
    case drummer = "Drummer (15)"

    public var id: String { rawValue }
}

/// Central reactive coordinator between SwiftUI, the PatternGenerator, PresetStore, and real-time DrumXYAudioUnit.
@MainActor
public final class DrumXYViewModel: ObservableObject {

    // MARK: - Navigation & UI State
    @Published public var activePage: DrumXYPage = .drummer
    @Published public var patternBankTab: PatternBankTab = .genre
    @Published public var showPresetSheet: Bool = false
    @Published public var selectedKitPart: DrumPartID = .kick

    // MARK: - Core Plugin State
    @Published public var currentPresetName: String = "Arena Rock Session"
    @Published public var drummerEnabled: Bool = true
    @Published public var exportBarCount: Int = 4 // 4 or 8 bars (Requirement 9)
    @Published public var activeSlotIndex: Int = 1 // Starts on Verse 1
    @Published public var slots: [PatternSlotState] = PatternSlotState.defaultTwentySlots()
    @Published public var song: SongArrangement = SongArrangement()
    @Published public var kitMap: KitMap = KitMap.oneShotDefault()

    // MARK: - Live Visual & Transport State
    @Published public var previewGrid: SequencerStepGrid = .empty
    @Published public var isPlaying: Bool = false
    @Published public var currentStep: Int = 0
    @Published public var currentBar: Int = 0
    @Published public var currentTempo: Double = 120.0
    @Published public var recentHitMask: UInt32 = 0
    @Published public var activeSongBlockIndex: Int? = nil

    // MARK: - Saved Libraries
    @Published public var userPresets: [DrumXYPreset] = []
    @Published public var userKitMaps: [KitMap] = []

    // MARK: - Standalone Local Preview Clock (when running outside a DAW)
    @Published public var standalonePlaying: Bool = false
    private var standaloneTimer: Timer?
    private var standaloneBeat: Double = 0.0

    // MARK: - AudioUnit Bridge
    public weak var audioUnit: DrumXYAudioUnit?
    private var transportTimer: Timer?
    private let stateCacheLock = NSLock()
    private nonisolated(unsafe) var cachedStateJSON: Data?
    private var pendingStateSaveWorkItem: DispatchWorkItem?
    private var lastSyncedAUValues: [AUParameterAddress: Float] = [:]

    public init(audioUnit: DrumXYAudioUnit? = nil) {
        self.audioUnit = audioUnit
        self.userPresets = PresetStore.shared.loadUserPresets()
        self.userKitMaps = PresetStore.shared.loadUserKitMaps()

        if let au = audioUnit {
            bindAudioUnit(au)
        }

        rebuildAndPushTimeline()
        startTransportPolling()
    }

    deinit {
        transportTimer?.invalidate()
        standaloneTimer?.invalidate()
    }

    public func bindAudioUnit(_ au: DrumXYAudioUnit) {
        self.audioUnit = au
        au.setDrummerEnabled(drummerEnabled)

        au.onHostParameterChange = { [weak self] address, value in
            Task { @MainActor [weak self] in
                self?.handleHostParameterChange(address: address, value: value)
            }
        }

        au.onStateRequested = { [weak self] in
            guard let self else { return nil }
            return self.readCachedStateJSON()
        }

        au.onStateRestored = { [weak self] data in
            Task { @MainActor [weak self] in
                guard let self,
                      let restored = try? JSONDecoder().decode(DrumXYPreset.self, from: data) else { return }
                self.applyPreset(restored)
            }
        }

        rebuildAndPushTimeline()
    }

    // MARK: - Active Slot Helpers

    public var activeSlot: PatternSlotState {
        get {
            let safe = max(0, min(slots.count - 1, activeSlotIndex))
            return slots[safe]
        }
        set {
            let safe = max(0, min(slots.count - 1, activeSlotIndex))
            slots[safe] = newValue
            syncParametersToAU()
            rebuildAndPushTimeline()
        }
    }

    public var currentDrummer: DrummerProfile {
        DrummerCatalog.drummer(id: activeSlot.drummerId)
    }

    public var currentPattern: DrumPatternDefinition {
        PatternLibrary.shared.pattern(id: activeSlot.patternId)
    }

    public var availableGenrePatterns: [DrumPatternDefinition] {
        PatternLibrary.shared.genrePatterns(for: activeSlot.genre)
    }

    public var availableDrummerPatterns: [DrumPatternDefinition] {
        PatternLibrary.shared.drummerPatterns(for: activeSlot.drummerId)
    }

    // MARK: - User Actions: Drummer On/Off & Slots

    public func setDrummerEnabled(_ enabled: Bool) {
        drummerEnabled = enabled
        audioUnit?.setDrummerEnabled(enabled)
    }

    public func setExportBarCount(_ bars: Int) {
        let clamped = (bars == 8) ? 8 : 4
        guard exportBarCount != clamped else { return }
        exportBarCount = clamped
        rebuildAndPushTimeline()
    }

    public func selectSlot(_ index: Int) {
        let clamped = max(0, min(slots.count - 1, index))
        activeSlotIndex = clamped
        patternBankTab = currentPattern.isDrummerUnique ? .drummer : .genre
        syncParametersToAU()
        rebuildAndPushTimeline()
    }

    public func renameSlot(_ index: Int, newName: String) {
        guard index >= 0 && index < slots.count else { return }
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        slots[index].name = String(trimmed.prefix(20))
    }

    public func copySlot(from sourceIndex: Int, to destIndex: Int) {
        guard sourceIndex >= 0, sourceIndex < slots.count, destIndex >= 0, destIndex < slots.count else { return }
        var copy = slots[sourceIndex]
        let existingName = slots[destIndex].name
        copy = PatternSlotState(
            index: destIndex,
            name: existingName,
            genre: copy.genre,
            drummerId: copy.drummerId,
            patternId: copy.patternId,
            macros: copy.macros,
            variantSeed: copy.variantSeed,
            variantCounter: copy.variantCounter,
            mutedGroups: copy.mutedGroups,
            customKS: copy.customKS,
            leadHand: copy.leadHand,
            handRate: copy.handRate,
            timeFeel: copy.timeFeel,
            fillType: copy.fillType,
            crashPlacement: copy.crashPlacement,
            flamsEnabled: copy.flamsEnabled,
            kickSnareLocked: copy.kickSnareLocked,
            lockedKickSnareSourceName: copy.lockedKickSnareSourceName
        )
        slots[destIndex] = copy
        if destIndex == activeSlotIndex {
            syncParametersToAU()
            rebuildAndPushTimeline()
        }
    }

    // MARK: - User Actions: Genre, Drummer, Pattern

    public func selectGenre(_ genre: DrumGenre) {
        var s = activeSlot
        s.genre = genre
        let drummers = DrummerCatalog.drummers(for: genre)
        let firstDrummer = drummers.first!
        s.drummerId = firstDrummer.id
        let pat = PatternLibrary.shared.genrePatterns(for: genre).first!
        s.patternId = pat.id
        s.macros = pat.defaultMacros
        s.variantSeed = 0
        s.variantCounter = 0
        if !s.kickSnareLocked {
            s.customKS.clearAll()
        }
        patternBankTab = .genre
        activeSlot = s
    }

    public func selectDrummer(_ drummer: DrummerProfile) {
        var s = activeSlot
        s.genre = drummer.genre
        s.drummerId = drummer.id
        if patternBankTab == .drummer {
            let pat = PatternLibrary.shared.drummerPatterns(for: drummer.id).first!
            s.patternId = pat.id
            s.macros = pat.defaultMacros
        } else {
            // Keep genre pattern if valid for genre, blend drummer's default humanize/swing
            let pat = PatternLibrary.shared.pattern(id: s.patternId)
            if pat.genre != drummer.genre || pat.isDrummerUnique {
                let firstGenrePat = PatternLibrary.shared.genrePatterns(for: drummer.genre).first!
                s.patternId = firstGenrePat.id
                s.macros = firstGenrePat.defaultMacros
            }
        }
        s.variantSeed = 0
        s.variantCounter = 0
        if !s.kickSnareLocked {
            s.customKS.clearAll()
        }
        activeSlot = s
    }

    public func selectPattern(_ pattern: DrumPatternDefinition) {
        var s = activeSlot
        s.patternId = pattern.id
        s.macros = pattern.defaultMacros
        s.variantSeed = 0
        s.variantCounter = 0
        if !s.kickSnareLocked {
            s.customKS.clearAll()
        }
        activeSlot = s
    }

    // MARK: - User Actions: Macros, XY Pad, Reset Defaults (Requirements 2, 3, 11)

    public func updateMacros(_ transform: (inout MacroSettings) -> Void) {
        var s = activeSlot
        transform(&s.macros)
        activeSlot = s
    }

    public func resetAllMacrosToPatternDefault() {
        var s = activeSlot
        s.macros = currentPattern.defaultMacros
        s.variantSeed = 0
        s.variantCounter = 0
        s.leadHand = .auto
        s.handRate = .auto
        s.timeFeel = .normal
        s.fillType = .auto
        s.crashPlacement = .auto
        s.flamsEnabled = true
        s.customKS.clearAll()
        s.kickSnareLocked = false
        s.lockedKickSnareSourceName = nil
        activeSlot = s
    }

    public func setLeadHand(_ mode: LeadHandOverride) {
        var s = activeSlot
        s.leadHand = mode
        activeSlot = s
    }

    public func setHandRate(_ rate: HandSubdivisionOverride) {
        var s = activeSlot
        s.handRate = rate
        activeSlot = s
    }

    public func setTimeFeel(_ feel: TimeFeelMode) {
        var s = activeSlot
        s.timeFeel = feel
        activeSlot = s
    }

    public func setFillType(_ fillType: FillCharacterOverride) {
        var s = activeSlot
        s.fillType = fillType
        activeSlot = s
    }

    public func setCrashPlacement(_ placement: CrashPlacementMode) {
        var s = activeSlot
        s.crashPlacement = placement
        activeSlot = s
    }

    public func toggleFlams() {
        var s = activeSlot
        s.flamsEnabled.toggle()
        activeSlot = s
    }

    public func resetSingleMacro(_ keyPath: WritableKeyPath<MacroSettings, Double>) {
        let def = currentPattern.defaultMacros
        updateMacros { m in
            m[keyPath: keyPath] = def[keyPath: keyPath]
        }
    }

    public func resetXYToPatternDefault() {
        let def = currentPattern.defaultMacros
        updateMacros { m in
            m.xyComplexity = def.xyComplexity
            m.xyIntensity = def.xyIntensity
        }
    }

    // MARK: - User Actions: Regenerate Variant (Requirement 5)

    public func regeneratePatternVariant() {
        var s = activeSlot
        let entropy = UInt64.random(in: 1...UInt64.max)
        s.variantSeed = (s.variantSeed == 0 ? 0xD1B54A32D192ED03 : s.variantSeed) ^ entropy
        if s.variantSeed == 0 { s.variantSeed = 1 }
        s.variantCounter += 1
        activeSlot = s
    }

    public func clearPatternVariant() {
        var s = activeSlot
        s.variantSeed = 0
        s.variantCounter = 0
        activeSlot = s
    }

    // MARK: - User Actions: Part Mute Toggles (Requirement 6)

    public func togglePartGroupMute(_ group: DrumPartGroup) {
        var s = activeSlot
        if s.mutedGroups.contains(group) {
            s.mutedGroups.remove(group)
        } else {
            s.mutedGroups.insert(group)
        }
        activeSlot = s
    }

    public func soloPartGroup(_ group: DrumPartGroup) {
        var s = activeSlot
        let allCore = Set(DrumPartGroup.allCases.filter { $0.isCore })
        let currentlySoloed = (s.mutedGroups == allCore.subtracting([group]))
        if currentlySoloed {
            s.mutedGroups.removeAll()
        } else {
            s.mutedGroups = allCore.subtracting([group])
        }
        activeSlot = s
    }

    // MARK: - User Actions: Custom Kick & Snare Sequencer Drawing (Requirement 4, full 4/8 bars)

    public func cycleCustomKickStep(_ step: Int) {
        guard step >= 0 && step < CustomKickSnareOverride.maxSteps else { return }
        var s = activeSlot
        if !s.customKS.kickEnabled {
            s.customKS.kickSteps = CustomKickSnareOverride.normalizedSteps(currentPattern.kickSteps)
            s.customKS.kickEnabled = true
        }
        // Cycle: Off (0) -> Loud (3) -> Normal (2) -> Ghost (1) -> Off (0)
        let cur = s.customKS.kickSteps[step]
        let next: Int = (cur == 0) ? 3 : (cur == 3 ? 2 : (cur == 2 ? 1 : 0))
        s.customKS.kickSteps[step] = next
        activeSlot = s
    }

    public func setCustomKickStep(_ step: Int, level: Int) {
        guard step >= 0 && step < CustomKickSnareOverride.maxSteps else { return }
        var s = activeSlot
        if !s.customKS.kickEnabled {
            s.customKS.kickSteps = CustomKickSnareOverride.normalizedSteps(currentPattern.kickSteps)
            s.customKS.kickEnabled = true
        }
        s.customKS.kickSteps[step] = max(0, min(3, level))
        activeSlot = s
    }

    public func cycleCustomSnareStep(_ step: Int) {
        guard step >= 0 && step < CustomKickSnareOverride.maxSteps else { return }
        var s = activeSlot
        if !s.customKS.snareEnabled {
            s.customKS.snareSteps = CustomKickSnareOverride.normalizedSteps(currentPattern.snareSteps)
            s.customKS.snareEnabled = true
        }
        let cur = s.customKS.snareSteps[step]
        let next: Int = (cur == 0) ? 3 : (cur == 3 ? 2 : (cur == 2 ? 1 : 0))
        s.customKS.snareSteps[step] = next
        activeSlot = s
    }

    public func setCustomSnareStep(_ step: Int, level: Int) {
        guard step >= 0 && step < CustomKickSnareOverride.maxSteps else { return }
        var s = activeSlot
        if !s.customKS.snareEnabled {
            s.customKS.snareSteps = CustomKickSnareOverride.normalizedSteps(currentPattern.snareSteps)
            s.customKS.snareEnabled = true
        }
        s.customKS.snareSteps[step] = max(0, min(3, level))
        activeSlot = s
    }

    public func tileFirstTwoBarsCustomKickSnare() {
        var s = activeSlot
        if s.customKS.kickEnabled {
            for i in 32..<CustomKickSnareOverride.maxSteps {
                s.customKS.kickSteps[i] = s.customKS.kickSteps[i % 32]
            }
        }
        if s.customKS.snareEnabled {
            for i in 32..<CustomKickSnareOverride.maxSteps {
                s.customKS.snareSteps[i] = s.customKS.snareSteps[i % 32]
            }
        }
        activeSlot = s
    }

    public func clearCustomKickSnare() {
        var s = activeSlot
        s.customKS.clearAll()
        s.kickSnareLocked = false
        s.lockedKickSnareSourceName = nil
        activeSlot = s
    }

    /// v1.5.0 One-Tap Lock K/S Groove Hybridizer:
    /// Freezes the current pattern's Kick & Snare so browsing any of the 39 drummers & 780 patterns
    /// layers their hats, ride, toms, crashes, swing, humanize, and fills right on top.
    public func toggleKickSnareHybridLock() {
        var s = activeSlot
        if s.kickSnareLocked {
            s.kickSnareLocked = false
            s.lockedKickSnareSourceName = nil
            s.customKS.clearAll()
        } else {
            let hadCustom = s.customKS.kickEnabled || s.customKS.snareEnabled
            if !s.customKS.kickEnabled {
                s.customKS.kickSteps = CustomKickSnareOverride.normalizedSteps(currentPattern.kickSteps)
                s.customKS.kickEnabled = true
            }
            if !s.customKS.snareEnabled {
                s.customKS.snareSteps = CustomKickSnareOverride.normalizedSteps(currentPattern.snareSteps)
                s.customKS.snareEnabled = true
            }
            s.kickSnareLocked = true
            s.lockedKickSnareSourceName = hadCustom ? "Custom K/S" : "\(s.genre.rawValue) · \(currentPattern.name)"
        }
        activeSlot = s
    }

    public func toggleCustomKickLock() {
        var s = activeSlot
        if s.customKS.kickEnabled {
            s.customKS.kickEnabled = false
            if !s.customKS.snareEnabled {
                s.kickSnareLocked = false
                s.lockedKickSnareSourceName = nil
            }
        } else {
            s.customKS.kickSteps = CustomKickSnareOverride.normalizedSteps(currentPattern.kickSteps)
            s.customKS.kickEnabled = true
        }
        activeSlot = s
    }

    public func toggleCustomSnareLock() {
        var s = activeSlot
        if s.customKS.snareEnabled {
            s.customKS.snareEnabled = false
            if !s.customKS.kickEnabled {
                s.kickSnareLocked = false
                s.lockedKickSnareSourceName = nil
            }
        } else {
            s.customKS.snareSteps = CustomKickSnareOverride.normalizedSteps(currentPattern.snareSteps)
            s.customKS.snareEnabled = true
        }
        activeSlot = s
    }

    // MARK: - User Actions: Kit Map & Auditioning (Requirements 7 & 8)

    public func updateKitPart(_ config: KitPartConfig) {
        kitMap.updateConfig(config)
        rebuildAndPushTimeline()
    }

    public func updateKitMapSettings(_ transform: (inout KitMap) -> Void) {
        transform(&kitMap)
        rebuildAndPushTimeline()
    }

    /// Auditions any MIDI piano key directly through the AUv3 MIDI Out into OneShot!
    public func auditionMIDINote(_ midiNote: Int, velocity: Int = 104) {
        let note = UInt8(max(0, min(127, midiNote)))
        let vel = UInt8(max(1, min(127, velocity)))
        let ch = UInt8(kitMap.midiChannel & 0x0F)
        audioUnit?.sendAuditionNote(note, velocity: vel, channel: ch, isNoteOn: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { [weak audioUnit] in
            audioUnit?.sendAuditionNote(note, velocity: 0, channel: ch, isNoteOn: false)
        }
    }

    public func auditionPart(_ part: DrumPartID) {
        let cfg = kitMap.config(for: part)
        let vel = Int(cfg.mappedVelocity(from: 108))
        auditionMIDINote(cfg.midiNote, velocity: vel)
    }

    // MARK: - User Actions: Song Mode (Requirement 13)

    public func setSongModeEnabled(_ enabled: Bool) {
        song.isEnabled = enabled
        audioUnit?.setParameterValue(enabled ? 1.0 : 0.0, forAddress: DrumXYParamAddress.songMode.rawValue)
        rebuildAndPushTimeline()
    }

    public func addSongBlock(slotIndex: Int, bars: Int = 4) {
        let safeIdx = max(0, min(slots.count - 1, slotIndex))
        let role = SongSectionRole.inferred(from: slots[safeIdx].name)
        song.blocks.append(SongBlock(slotIndex: safeIdx, bars: bars, sectionRole: role))
        rebuildAndPushTimeline()
    }

    /// Inserts a dedicated Suspense Break / Pickup Fill block (at end or directly after a specific index).
    public func addSongBreakBlock(afterIndex: Int? = nil,
                                  duration: BreakDuration = .oneBar,
                                  entry: BreakEntryHit = .silence,
                                  pickupFill: BreakPickupFill = .last2Beats) {
        let breakBlock = SongBlock(
            kind: .breakFill,
            slotIndex: activeSlotIndex,
            bars: 1,
            sectionRole: .breakdown,
            transitionStyle: .direct,
            crescendo: false,
            crashMode: .off,
            breakDuration: duration,
            breakEntry: entry,
            breakPickupFill: pickupFill,
            breakFillStyle: .auto
        )
        if let idx = afterIndex, idx >= 0 && idx < song.blocks.count {
            song.blocks.insert(breakBlock, at: idx + 1)
        } else {
            song.blocks.append(breakBlock)
        }
        rebuildAndPushTimeline()
    }

    public func removeSongBlock(id: UUID) {
        song.blocks.removeAll { $0.id == id }
        rebuildAndPushTimeline()
    }

    public func moveSongBlock(id: UUID, direction: Int) {
        guard let idx = song.blocks.firstIndex(where: { $0.id == id }) else { return }
        let target = idx + direction
        guard target >= 0 && target < song.blocks.count else { return }
        song.blocks.swapAt(idx, target)
        rebuildAndPushTimeline()
    }

    public func updateSongBlock(_ block: SongBlock) {
        if let idx = song.blocks.firstIndex(where: { $0.id == block.id }) {
            song.blocks[idx] = block
            rebuildAndPushTimeline()
        }
    }

    public func duplicateSongBlock(id: UUID) {
        guard let idx = song.blocks.firstIndex(where: { $0.id == id }) else { return }
        let src = song.blocks[idx]
        let copy = SongBlock(
            kind: src.kind,
            slotIndex: src.slotIndex,
            bars: src.bars,
            sectionRole: src.sectionRole,
            transitionStyle: src.transitionStyle,
            crescendo: src.crescendo,
            crashMode: src.crashMode,
            breakDuration: src.breakDuration,
            breakEntry: src.breakEntry,
            breakPickupFill: src.breakPickupFill,
            breakFillStyle: src.breakFillStyle
        )
        song.blocks.insert(copy, at: idx + 1)
        rebuildAndPushTimeline()
    }

    public func toggleSongSmartTransitions() {
        song.smartTransitions.toggle()
        rebuildAndPushTimeline()
    }

    public func toggleSongLoop() {
        song.loopSong.toggle()
        rebuildAndPushTimeline()
    }

    // MARK: - MIDI Export for Drag-and-Drop (Requirement 9)

    public func currentExportMIDIData() -> (data: Data, fileName: String) {
        let bars = (exportBarCount == 8) ? 8 : 4
        let compiled = PatternGenerator.compilePattern(slot: activeSlot, kitMap: kitMap, bars: bars, tempo: currentTempo)
        let title = "DrumXY_\(activeSlot.name)_\(currentPattern.name)_\(bars)bars"
        let data = MIDIFileExporter.makeMIDIFileData(events: compiled.events,
                                                     totalBeats: compiled.totalBeats,
                                                     tempoBPM: currentTempo,
                                                     trackName: title)
        return (data, title)
    }

    public func currentSongMIDIData() -> (data: Data, fileName: String) {
        let compiled = PatternGenerator.compileSong(slots: slots, song: song, kitMap: kitMap, tempo: currentTempo)
        let title = "DrumXY_Song_\(currentPresetName)_\(song.totalBars)bars"
        let data = MIDIFileExporter.makeMIDIFileData(events: compiled.events,
                                                     totalBeats: compiled.totalBeats,
                                                     tempoBPM: currentTempo,
                                                     trackName: title)
        return (data, title)
    }

    // MARK: - Presets & Kit Map Save/Load (Requirement 15)

    public func makeCurrentPresetSnapshot(name: String) -> DrumXYPreset {
        DrumXYPreset(
            name: name,
            drummerEnabled: drummerEnabled,
            activeSlotIndex: activeSlotIndex,
            exportBarCount: exportBarCount,
            slots: slots,
            song: song,
            kitMap: kitMap
        )
    }

    public func saveCurrentPreset(named name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        var preset = makeCurrentPresetSnapshot(name: clean)
        if let existing = userPresets.first(where: { $0.name.caseInsensitiveCompare(clean) == .orderedSame }) {
            preset.id = existing.id
        }
        PresetStore.shared.saveUserPreset(preset)
        currentPresetName = clean
        userPresets = PresetStore.shared.loadUserPresets()
    }

    public func applyPreset(_ preset: DrumXYPreset) {
        currentPresetName = preset.name
        drummerEnabled = preset.drummerEnabled
        exportBarCount = (preset.exportBarCount == 8) ? 8 : 4
        slots = preset.slots.count == 20 ? preset.slots : PatternSlotState.defaultTwentySlots()
        activeSlotIndex = max(0, min(slots.count - 1, preset.activeSlotIndex))
        song = preset.song
        kitMap = preset.kitMap
        patternBankTab = currentPattern.isDrummerUnique ? .drummer : .genre
        audioUnit?.setDrummerEnabled(drummerEnabled)
        syncParametersToAU()
        rebuildAndPushTimeline()
    }

    public func deleteUserPreset(_ preset: DrumXYPreset) {
        PresetStore.shared.deleteUserPreset(id: preset.id)
        userPresets = PresetStore.shared.loadUserPresets()
    }

    public func saveCurrentKitMap(named name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        var map = kitMap
        map.name = clean
        if let existing = userKitMaps.first(where: { $0.name.caseInsensitiveCompare(clean) == .orderedSame }) {
            map.id = existing.id
        } else {
            map.id = UUID()
        }
        kitMap = map
        PresetStore.shared.saveUserKitMap(map)
        userKitMaps = PresetStore.shared.loadUserKitMaps()
    }

    public func applyKitMap(_ map: KitMap) {
        kitMap = map
        rebuildAndPushTimeline()
    }

    public func deleteUserKitMap(_ map: KitMap) {
        PresetStore.shared.deleteUserKitMap(id: map.id)
        userKitMaps = PresetStore.shared.loadUserKitMaps()
    }

    // MARK: - Standalone Local Transport Preview (for testing inside standalone DrumXY app)

    public func toggleStandalonePreview() {
        standalonePlaying.toggle()
        if standalonePlaying {
            standaloneBeat = 0.0
            standaloneTimer?.invalidate()
            standaloneTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.standalonePlaying else { return }
                    let beatsPerSec = self.currentTempo / 60.0
                    self.standaloneBeat += beatsPerSec * (1.0 / 30.0)
                    let totalBeats = self.song.isEnabled ? max(1.0, self.song.totalBeats) : Double(self.exportBarCount * 4)
                    if self.standaloneBeat >= totalBeats { self.standaloneBeat = 0 }
                    self.isPlaying = true
                    let totalSteps = self.exportBarCount * 16
                    self.currentStep = Int(floor(self.standaloneBeat * 4.0)) % max(16, totalSteps)
                    self.currentBar = Int(floor(self.standaloneBeat / 4.0))
                    self.updateActiveSongBlock(forBeat: self.standaloneBeat)
                }
            }
        } else {
            standaloneTimer?.invalidate()
            standaloneTimer = nil
            isPlaying = false
        }
    }

    private nonisolated func readCachedStateJSON() -> Data? {
        stateCacheLock.lock()
        defer { stateCacheLock.unlock() }
        return cachedStateJSON
    }

    /// Debounced background JSON state caching so 120Hz XY/knob drags never block the main UI thread.
    private func scheduleStateJSONRefresh(immediate: Bool = false) {
        pendingStateSaveWorkItem?.cancel()
        let snapshot = makeCurrentPresetSnapshot(name: currentPresetName)
        if immediate {
            if let encoded = try? JSONEncoder().encode(snapshot) {
                stateCacheLock.lock()
                cachedStateJSON = encoded
                stateCacheLock.unlock()
            }
            return
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if let encoded = try? JSONEncoder().encode(snapshot) {
                self.stateCacheLock.lock()
                self.cachedStateJSON = encoded
                self.stateCacheLock.unlock()
            }
        }
        pendingStateSaveWorkItem = work
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    // MARK: - Internal Engine Compilation & Sync

    public func rebuildAndPushTimeline() {
        scheduleStateJSONRefresh(immediate: cachedStateJSON == nil)
        // Compile active slot for full 4 or 8 bars (synced 1:1 with live loop, sequencer, and MIDI export)
        let activeBars = (exportBarCount == 8) ? 8 : 4
        let patternCompiled = PatternGenerator.compilePattern(slot: activeSlot, kitMap: kitMap, bars: activeBars, tempo: currentTempo)
        self.previewGrid = patternCompiled.previewGrid

        let activeCompiled: CompiledTimeline
        if song.isEnabled && !song.blocks.isEmpty {
            activeCompiled = PatternGenerator.compileSong(slots: slots, song: song, kitMap: kitMap, tempo: currentTempo)
        } else {
            activeCompiled = patternCompiled
        }

        if let au = audioUnit {
            activeCompiled.events.withUnsafeBufferPointer { buf in
                au.updateTimelineEvents(
                    buf.baseAddress,
                    count: buf.count,
                    loopLengthBeats: activeCompiled.totalBeats,
                    loopEnabled: activeCompiled.loopEnabled
                )
            }
        }
    }

    private func syncParametersToAU() {
        guard let au = audioUnit else { return }
        let m = activeSlot.macros
        let updates: [(AUParameterAddress, Float)] = [
            (DrumXYParamAddress.drummerEnabled.rawValue, drummerEnabled ? 1.0 : 0.0),
            (DrumXYParamAddress.xyComplexity.rawValue, Float(m.xyComplexity)),
            (DrumXYParamAddress.xyIntensity.rawValue, Float(m.xyIntensity)),
            (DrumXYParamAddress.humanize.rawValue, Float(m.humanize)),
            (DrumXYParamAddress.swing.rawValue, Float(m.swing)),
            (DrumXYParamAddress.fillAmount.rawValue, Float(m.fillAmount)),
            (DrumXYParamAddress.fillComplexity.rawValue, Float(m.fillComplexity)),
            (DrumXYParamAddress.ghostNotes.rawValue, Float(m.ghostNotes)),
            (DrumXYParamAddress.activeSlot.rawValue, Float(activeSlotIndex)),
            (DrumXYParamAddress.songMode.rawValue, song.isEnabled ? 1.0 : 0.0)
        ]
        for (addr, val) in updates {
            if let prev = lastSyncedAUValues[addr], abs(prev - val) < 0.0005 {
                continue
            }
            lastSyncedAUValues[addr] = val
            au.setParameterValue(val, forAddress: addr)
        }
    }

    private func handleHostParameterChange(address: AUParameterAddress, value: AUValue) {
        guard let param = DrumXYParamAddress(rawValue: address) else { return }
        switch param {
        case .drummerEnabled:
            drummerEnabled = value >= 0.5
        case .xyComplexity:
            updateMacros { $0.xyComplexity = Double(max(0, min(1, value))) }
        case .xyIntensity:
            updateMacros { $0.xyIntensity = Double(max(0, min(1, value))) }
        case .humanize:
            updateMacros { $0.humanize = Double(max(0, min(1, value))) }
        case .swing:
            updateMacros { $0.swing = Double(max(0, min(1, value))) }
        case .fillAmount:
            updateMacros { $0.fillAmount = Double(max(0, min(1, value))) }
        case .fillComplexity:
            updateMacros { $0.fillComplexity = Double(max(0, min(1, value))) }
        case .ghostNotes:
            updateMacros { $0.ghostNotes = Double(max(0, min(1, value))) }
        case .activeSlot:
            selectSlot(Int(value.rounded()))
        case .songMode:
            song.isEnabled = value >= 0.5
            rebuildAndPushTimeline()
        @unknown default:
            break
        }
    }

    private func startTransportPolling() {
        transportTimer?.invalidate()
        transportTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let au = self.audioUnit else { return }
                let snap = au.transportSnapshot()
                let newPlaying = snap.isPlaying
                let newStep = Int(snap.currentStep)
                let newBar = Int(snap.currentBar)

                // Diff-guarded updates: zero SwiftUI re-renders when transport is idle or unchanged!
                if self.isPlaying != newPlaying { self.isPlaying = newPlaying }
                if self.currentStep != newStep { self.currentStep = newStep }
                if self.currentBar != newBar { self.currentBar = newBar }
                if self.recentHitMask != snap.activePartMask { self.recentHitMask = snap.activePartMask }

                if snap.tempo >= 20.0 && snap.tempo <= 400.0 {
                    if abs(self.currentTempo - snap.tempo) > 1.0 {
                        self.currentTempo = snap.tempo
                        self.rebuildAndPushTimeline()
                    }
                }
                if self.song.isEnabled {
                    self.updateActiveSongBlock(forBeat: snap.loopBeat)
                } else if self.activeSongBlockIndex != nil {
                    self.activeSongBlockIndex = nil
                }
            }
        }
    }

    private func updateActiveSongBlock(forBeat beat: Double) {
        guard song.isEnabled, !song.blocks.isEmpty else {
            if activeSongBlockIndex != nil { activeSongBlockIndex = nil }
            return
        }
        var acc = 0.0
        for (idx, block) in song.blocks.enumerated() {
            let dur = block.durationBeats
            if beat >= acc && beat < acc + dur {
                if activeSongBlockIndex != idx { activeSongBlockIndex = idx }
                return
            }
            acc += dur
        }
        if activeSongBlockIndex != nil { activeSongBlockIndex = nil }
    }
}
