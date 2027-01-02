import XCTest
import SwiftUI
import UIKit
import AudioToolbox
@testable import DrumXY

final class DrumXYSmokeTests: XCTestCase {

    func testPatternLibraryIntegrity() {
        let lib = PatternLibrary.shared
        XCTAssertEqual(DrumGenre.allCases.count, 13)
        XCTAssertEqual(DrummerCatalog.allDrummers.count, 39)
        XCTAssertEqual(lib.totalPatternCount, 780)

        for genre in DrumGenre.allCases {
            let gPats = lib.genrePatterns(for: genre)
            XCTAssertEqual(gPats.count, 15, "Genre \(genre.rawValue) should have 15 patterns")
            let drummers = DrummerCatalog.drummers(for: genre)
            XCTAssertEqual(drummers.count, 3)
            for drummer in drummers {
                let dPats = lib.drummerPatterns(for: drummer.id)
                XCTAssertEqual(dPats.count, 15, "Drummer \(drummer.name) should have 15 patterns")
            }
        }

        let percDrummers = DrummerCatalog.drummers(for: .percussion)
        XCTAssertEqual(percDrummers.map(\.roleTitle), ["Middle Eastern", "Folk", "Asian"])
    }

    func testKitPartsTenBasePlusFiveCustom() {
        XCTAssertEqual(DrumPartID.baseParts.count, 10)
        XCTAssertEqual(DrumPartID.customParts.count, 5)
        XCTAssertEqual(DrumPartID.baseParts.map(\.defaultName), [
            "Kick", "Snare", "Open Hi-Hat", "Closed Hi-Hat", "Hi-Hat Pedal Closed",
            "High Tom", "Mid Tom", "Low Tom", "Crash", "Ride Cymbal"
        ])
    }

    func testEngineLoopBoundsAndHiHatChoke() {
        let kit = KitMap.oneShotDefault()
        var slot = PatternSlotState.defaultTwentySlots()[1]
        slot.macros.swing = 0.8
        slot.macros.humanize = 1.0
        slot.macros.fillAmount = 0.9

        let compiled4 = PatternGenerator.compilePattern(slot: slot, kitMap: kit, bars: 4, tempo: 120.0)
        XCTAssertEqual(compiled4.previewGrid.barCount, 4)
        XCTAssertEqual(compiled4.previewGrid.stepCount, 64)
        XCTAssertTrue(compiled4.events.allSatisfy { $0.beatPosition >= 0 && $0.beatPosition < compiled4.totalBeats })

        let compiled8 = PatternGenerator.compilePattern(slot: slot, kitMap: kit, bars: 8, tempo: 120.0)
        XCTAssertEqual(compiled8.previewGrid.barCount, 8)
        XCTAssertEqual(compiled8.previewGrid.stepCount, 128)
        XCTAssertTrue(compiled8.events.allSatisfy { $0.beatPosition >= 0 && $0.beatPosition < compiled8.totalBeats })
        XCTAssertFalse(compiled8.previewGrid.fillStepIndices.isEmpty)
    }

    func testNewGrooveFillCrashAndSongDropFeatures() {
        let kit = KitMap.oneShotDefault()
        var slot = PatternSlotState.defaultTwentySlots()[1]

        // 1. Time Feel (Half-Time & Double-Time) + Lead Hand + Rate overrides
        for feel in TimeFeelMode.allCases {
            slot.timeFeel = feel
            slot.leadHand = .ride
            slot.handRate = .sixteenth
            let res = PatternGenerator.compilePattern(slot: slot, kitMap: kit, bars: 4, tempo: 120.0)
            XCTAssertGreaterThan(res.events.count, 20)
            XCTAssertTrue(res.events.contains { $0.partIndex == DrumPartID.ride.partIndex })
        }

        // 2. Crash Placement Off vs Every 2 Bars
        slot.timeFeel = .normal
        slot.leadHand = .auto
        slot.handRate = .auto
        slot.crashPlacement = .off
        let noCrash = PatternGenerator.compilePattern(slot: slot, kitMap: kit, bars: 4, tempo: 120.0)
        XCTAssertFalse(noCrash.events.contains { $0.partIndex == DrumPartID.crash.partIndex })

        slot.crashPlacement = .every2
        let twoBarCrash = PatternGenerator.compilePattern(slot: slot, kitMap: kit, bars: 4, tempo: 120.0)
        let crashEvents = twoBarCrash.events.filter { $0.partIndex == DrumPartID.crash.partIndex }
        XCTAssertEqual(crashEvents.count, 2)

        // 3. Silent Stop fill leaves the final beat(s) dead silent while marking fillStepIndices
        slot.fillType = .silentStop
        slot.macros.fillAmount = 0.30 // 1-beat stop on Beat 4 of Bar 4 (beats 15.0..<16.0)
        slot.macros.humanize = 0.0
        slot.macros.swing = 0.0
        let stopRes = PatternGenerator.compilePattern(slot: slot, kitMap: kit, bars: 4, tempo: 120.0)
        XCTAssertTrue(stopRes.previewGrid.fillStepIndices.contains(60))
        XCTAssertFalse(stopRes.events.contains { $0.beatPosition >= 15.0 && $0.beatPosition < 16.0 })

        // 4. Song Mode 1-Beat Drop Stop before Chorus -> silence on beat 15..16 + Crash on beat 16.0
        var slots = PatternSlotState.defaultTwentySlots()
        slots[2].macros.humanize = 0.0
        slots[2].macros.swing = 0.0
        slots[3].macros.humanize = 0.0
        var song = SongArrangement(isEnabled: true, loopSong: false, smartTransitions: true, blocks: [
            SongBlock(slotIndex: 2, bars: 4, sectionRole: .preChorus, transitionStyle: .dropStop1Beat),
            SongBlock(slotIndex: 3, bars: 4, sectionRole: .chorus, transitionStyle: .auto)
        ])
        let songCompiled = PatternGenerator.compileSong(slots: slots, song: song, kitMap: kit, tempo: 120.0)
        XCTAssertFalse(songCompiled.events.contains { $0.beatPosition >= 15.0 && $0.beatPosition < 16.0 })
        XCTAssertTrue(songCompiled.events.contains { $0.partIndex == DrumPartID.crash.partIndex && abs($0.beatPosition - 16.0) < 0.05 })
        // 5. Song Mode Build / Crescendo swells average velocity from Bar 1 -> Bar 4
        var crescSlots = PatternSlotState.defaultTwentySlots()
        crescSlots[2].macros.humanize = 0.0
        crescSlots[2].macros.fillAmount = 0.0
        let crescSong = SongArrangement(isEnabled: true, loopSong: false, smartTransitions: false, blocks: [
            SongBlock(slotIndex: 2, bars: 4, sectionRole: .preChorus, transitionStyle: .direct, crescendo: true)
        ])
        let crescCompiled = PatternGenerator.compileSong(slots: crescSlots, song: crescSong, kitMap: kit, tempo: 120.0)
        let bar1Vels = crescCompiled.events.filter { $0.beatPosition < 4.0 }.map { Double($0.velocity) }
        let bar4Vels = crescCompiled.events.filter { $0.beatPosition >= 12.0 && $0.beatPosition < 16.0 }.map { Double($0.velocity) }
        let avgBar1 = bar1Vels.reduce(0, +) / Double(max(1, bar1Vels.count))
        let avgBar4 = bar4Vels.reduce(0, +) / Double(max(1, bar4Vels.count))
        XCTAssertGreaterThan(avgBar4, avgBar1 + 8.0, "Crescendo block should swell velocity from Bar 1 to Bar 4")

        // 6. Percussion genre patterns compile cleanly for Middle Eastern, Folk, and Asian drummers
        for drummer in DrummerCatalog.drummers(for: .percussion) {
            var pSlot = PatternSlotState(index: 0, name: drummer.roleTitle, genre: .percussion, drummerId: drummer.id)
            pSlot.patternId = PatternLibrary.shared.drummerPatterns(for: drummer.id).first!.id
            let pRes = PatternGenerator.compilePattern(slot: pSlot, kitMap: kit, bars: 4, tempo: 114.0)
            XCTAssertGreaterThan(pRes.events.count, 20)
        }

        // 7. v1.9.0 Subtle 8-Bar Breath Arc on non-backbone voices (hats/cymbals lift from Bar 2 -> Bar 8 while Kick/Snare stay locked)
        var phraseSlot = PatternSlotState.defaultTwentySlots()[1]
        phraseSlot.macros.humanize = 0.0
        phraseSlot.macros.fillAmount = 0.0
        phraseSlot.macros.xyIntensity = 0.55
        let phrase8 = PatternGenerator.compilePattern(slot: phraseSlot, kitMap: kit, bars: 8, tempo: 120.0)
        let kickIdx = DrumPartID.kick.partIndex
        let snareIdx = DrumPartID.snare.partIndex
        let bar2HatVels = phrase8.events.filter { $0.beatPosition >= 4.0 && $0.beatPosition < 8.0 && $0.partIndex != kickIdx && $0.partIndex != snareIdx }.map { Double($0.velocity) }
        let bar8HatVels = phrase8.events.filter { $0.beatPosition >= 28.0 && $0.beatPosition < 32.0 && $0.partIndex != kickIdx && $0.partIndex != snareIdx }.map { Double($0.velocity) }
        let avgBar2 = bar2HatVels.reduce(0, +) / Double(max(1, bar2HatVels.count))
        let avgBar8 = bar8HatVels.reduce(0, +) / Double(max(1, bar8HatVels.count))
        XCTAssertGreaterThan(avgBar8, avgBar2 + 0.5, "8-bar human breath arc should lift non-backbone voices subtly from Bar 2 to Bar 8")

        song.isEnabled = false
    }

    func testRockSolidKickAndSnareVelocityConsistency() {
        let kit = KitMap.oneShotDefault()
        var slot = PatternSlotState.defaultTwentySlots()[1]
        slot.genre = .rock
        slot.macros.humanize = 0.45
        slot.macros.fillAmount = 0.0
        slot.macros.ghostNotes = 0.0

        let compiled = PatternGenerator.compilePattern(slot: slot, kitMap: kit, bars: 8, tempo: 120.0)
        let kickVels = compiled.events.filter { $0.partIndex == DrumPartID.kick.partIndex }.map { Int($0.velocity) }
        let snareVels = compiled.events.filter { $0.partIndex == DrumPartID.snare.partIndex && $0.velocity >= 70 }.map { Int($0.velocity) }

        XCTAssertGreaterThan(kickVels.count, 8)
        XCTAssertGreaterThan(snareVels.count, 8)
        XCTAssertLessThanOrEqual((kickVels.max() ?? 0) - (kickVels.min() ?? 0), 5, "Primary Kick hits must stay rock-solid within ±2.5 velocity across 8 bars")
        XCTAssertLessThanOrEqual((snareVels.max() ?? 0) - (snareVels.min() ?? 0), 5, "Primary Snare backbeats must stay rock-solid within ±2.5 velocity across 8 bars")
    }

    func testSmartPercussionDrummersAndExpandedCustomModes() {
        let percKit = KitMap.oneShotPercussion()

        // 1. All 3 Percussion drummers smartly drive enabled custom slots whose customGroove == .off
        for drummer in DrummerCatalog.drummers(for: .percussion) {
            var pSlot = PatternSlotState(index: 0, name: drummer.roleTitle, genre: .percussion, drummerId: drummer.id)
            pSlot.patternId = PatternLibrary.shared.drummerPatterns(for: drummer.id).first!.id
            pSlot.macros.fillAmount = 0.0
            let res = PatternGenerator.compilePattern(slot: pSlot, kitMap: percKit, bars: 4, tempo: 114.0)
            for customPart in DrumPartID.customParts {
                let hits = res.events.filter { $0.partIndex == customPart.partIndex }
                XCTAssertGreaterThan(hits.count, 0, "\(drummer.roleTitle) should smartly trigger \(customPart.rawValue) (\(percKit.config(for: customPart).displayName))")
            }
        }

        // 2. Non-Percussion drummers (e.g. Rock) leave custom slots with customGroove == .off strictly silent (100% manual)
        var rockSlot = PatternSlotState.defaultTwentySlots()[1]
        rockSlot.genre = .rock
        rockSlot.macros.fillAmount = 0.0
        let rockRes = PatternGenerator.compilePattern(slot: rockSlot, kitMap: percKit, bars: 4, tempo: 120.0)
        for customPart in DrumPartID.customParts {
            let hits = rockRes.events.filter { $0.partIndex == customPart.partIndex }
            XCTAssertEqual(hits.count, 0, "Rock drummer must NOT auto-trigger custom slot \(customPart.rawValue) when groove is Off")
        }

        // 3. Expanded manual modes: Snare Layer & Kick Layer lock 1:1 with primary Snares & Kicks
        var layerKit = KitMap.oneShotDefault()
        var c1 = layerKit.config(for: .custom1)
        c1.enabled = true
        c1.customName = "Clap Layer"
        c1.customGroove = .snareLayer
        layerKit.updateConfig(c1)

        var c2 = layerKit.config(for: .custom2)
        c2.enabled = true
        c2.customName = "Sub Kick"
        c2.customGroove = .kickLayer
        layerKit.updateConfig(c2)

        rockSlot.macros.humanize = 0.0
        rockSlot.macros.ghostNotes = 0.0
        let layerRes = PatternGenerator.compilePattern(slot: rockSlot, kitMap: layerKit, bars: 4, tempo: 120.0)
        let primarySnareCount = layerRes.events.filter { $0.partIndex == DrumPartID.snare.partIndex && $0.velocity >= 70 }.count
        let primaryKickCount = layerRes.events.filter { $0.partIndex == DrumPartID.kick.partIndex && $0.velocity >= 70 }.count
        let c1Count = layerRes.events.filter { $0.partIndex == DrumPartID.custom1.partIndex }.count
        let c2Count = layerRes.events.filter { $0.partIndex == DrumPartID.custom2.partIndex }.count
        XCTAssertGreaterThan(primarySnareCount, 0)
        XCTAssertGreaterThan(primaryKickCount, 0)
        XCTAssertEqual(c1Count, primarySnareCount, "Snare Layer custom slot should fire 1:1 with primary Snares")
        XCTAssertEqual(c2Count, primaryKickCount, "Kick Layer custom slot should fire 1:1 with primary Kicks")
    }

    @MainActor
    func testResetAndPatternSwitchClearUnlockedCustomKickSnare() {
        let vm = DrumXYViewModel(audioUnit: nil)
        vm.setCustomKickStep(0, level: 3)
        vm.setCustomSnareStep(4, level: 3)
        XCTAssertTrue(vm.activeSlot.customKS.kickEnabled)
        XCTAssertTrue(vm.activeSlot.customKS.snareEnabled)

        // Reset must clear custom K/S so the drummer's pattern plays again
        vm.resetAllMacrosToPatternDefault()
        XCTAssertFalse(vm.activeSlot.customKS.kickEnabled)
        XCTAssertFalse(vm.activeSlot.customKS.snareEnabled)
        XCTAssertFalse(vm.activeSlot.kickSnareLocked)

        // Drawing custom K/S without Lock K/S and picking a new pattern clears custom K/S
        vm.setCustomKickStep(2, level: 3)
        XCTAssertTrue(vm.activeSlot.customKS.kickEnabled)
        let otherPattern = vm.availableGenrePatterns[2]
        vm.selectPattern(otherPattern)
        XCTAssertFalse(vm.activeSlot.customKS.kickEnabled)
        XCTAssertFalse(vm.activeSlot.customKS.snareEnabled)
    }

    func testSongModeBreakFillAndPerBlockCrashControl() {
        let kit = KitMap.oneShotDefault()
        var slots = PatternSlotState.defaultTwentySlots()
        slots[2].macros.humanize = 0.0
        slots[2].macros.swing = 0.0
        slots[3].macros.humanize = 0.0
        slots[3].macros.swing = 0.0

        // 1. Pre-Chorus (4 bars = 0..16) -> 1-Bar Suspense Break (Silence + Last 2 Beats Fill = 16..20) -> Chorus (4 bars = 20..36)
        let song = SongArrangement(isEnabled: true, loopSong: false, smartTransitions: true, blocks: [
            SongBlock(slotIndex: 2, bars: 4, sectionRole: .preChorus, crashMode: .off),
            SongBlock(kind: .breakFill, slotIndex: 3, breakDuration: .oneBar, breakEntry: .silence, breakPickupFill: .last2Beats, breakFillStyle: .snare),
            SongBlock(slotIndex: 3, bars: 4, sectionRole: .chorus, crashMode: .every2Bars)
        ])
        let compiled = PatternGenerator.compileSong(slots: slots, song: song, kitMap: kit, tempo: 120.0)
        XCTAssertEqual(compiled.totalBeats, 36.0, accuracy: 0.01)

        // Pre-Chorus has crashMode == .off -> zero crashes in beats 0..<16
        let preCrashes = compiled.events.filter { $0.beatPosition < 16.0 && $0.partIndex == DrumPartID.crash.partIndex }
        XCTAssertEqual(preCrashes.count, 0)

        // First 2 beats of the 1-bar break (16..<18) are pure suspense silence
        let silentHalf = compiled.events.filter { $0.beatPosition >= 16.0 && $0.beatPosition < 18.0 }
        XCTAssertEqual(silentHalf.count, 0)

        // Last 2 beats of the 1-bar break (18..<20) play ONLY the snare pickup fill
        let pickupHalf = compiled.events.filter { $0.beatPosition >= 18.0 && $0.beatPosition < 20.0 }
        XCTAssertGreaterThan(pickupHalf.count, 3)

        // Chorus has crashMode == .every2Bars -> Crash on Beat 20.0 (Bar 1) and Beat 28.0 (Bar 3)
        let chorusCrashes = compiled.events.filter { $0.beatPosition >= 20.0 && $0.partIndex == DrumPartID.crash.partIndex }
        XCTAssertEqual(chorusCrashes.count, 2)
        XCTAssertTrue(chorusCrashes.contains { abs($0.beatPosition - 20.0) < 0.05 })
        XCTAssertTrue(chorusCrashes.contains { abs($0.beatPosition - 28.0) < 0.05 })

        // 2. Beat-level Break (2 Beats, Stop Hit on Beat 1 + Last 1 Beat Pickup Fill)
        let beatBreakSong = SongArrangement(isEnabled: true, loopSong: false, smartTransitions: true, blocks: [
            SongBlock(slotIndex: 2, bars: 4, sectionRole: .preChorus),
            SongBlock(kind: .breakFill, slotIndex: 3, breakDuration: .twoBeats, breakEntry: .stopHit, breakPickupFill: .last1Beat, breakFillStyle: .tomCascade),
            SongBlock(slotIndex: 3, bars: 4, sectionRole: .chorus, crashMode: .beat1)
        ])
        let beatCompiled = PatternGenerator.compileSong(slots: slots, song: beatBreakSong, kitMap: kit, tempo: 120.0)
        XCTAssertEqual(beatCompiled.totalBeats, 34.0, accuracy: 0.01)
        // Stop Hit fires Kick + Crash right at beat 16.0
        XCTAssertTrue(beatCompiled.events.contains { abs($0.beatPosition - 16.0) < 0.02 && $0.partIndex == DrumPartID.crash.partIndex })
        // Dead air in 16.25..<17.0, pickup fill in 17.0..<18.0, Chorus Crash at 18.0
        XCTAssertFalse(beatCompiled.events.contains { $0.beatPosition >= 16.2 && $0.beatPosition < 17.0 })
        XCTAssertTrue(beatCompiled.events.contains { $0.beatPosition >= 17.0 && $0.beatPosition < 18.0 })
        XCTAssertTrue(beatCompiled.events.contains { abs($0.beatPosition - 18.0) < 0.05 && $0.partIndex == DrumPartID.crash.partIndex })
    }

    @MainActor
    func testM3DropdownPresenterSingleTapSelectAndDismiss() {
        let presenter = M3DropdownPresenter()
        XCTAssertFalse(presenter.isPresented)
        var picked = ""
        presenter.present(
            title: "Lead Rate",
            from: CGRect(x: 100, y: 200, width: 90, height: 32),
            options: [
                M3MenuOption(title: "Auto", isSelected: true) { picked = "Auto" },
                M3MenuOption(title: "1/4", isSelected: false) { picked = "1/4" }
            ]
        )
        XCTAssertTrue(presenter.isPresented)
        XCTAssertEqual(presenter.options.count, 2)
        presenter.options[1].action()
        presenter.dismiss()
        XCTAssertEqual(picked, "1/4")
        XCTAssertFalse(presenter.isPresented)
    }

    @MainActor
    func testLockKickSnareHybridizerPreservesKSAcrossDrummers() {
        let vm = DrumXYViewModel(audioUnit: nil)
        vm.selectGenre(.grunge)
        let grungePattern = vm.currentPattern
        let expectedKick = CustomKickSnareOverride.normalizedSteps(grungePattern.kickSteps)
        let expectedSnare = CustomKickSnareOverride.normalizedSteps(grungePattern.snareSteps)

        vm.toggleKickSnareHybridLock()
        XCTAssertTrue(vm.activeSlot.kickSnareLocked)
        XCTAssertTrue(vm.activeSlot.customKS.kickEnabled)
        XCTAssertTrue(vm.activeSlot.customKS.snareEnabled)
        XCTAssertNotNil(vm.activeSlot.lockedKickSnareSourceName)

        // Switch genre/drummer/pattern while locked -> Kick & Snare stay frozen from Grunge!
        vm.selectGenre(.percussion)
        XCTAssertEqual(vm.activeSlot.genre, .percussion)
        XCTAssertTrue(vm.activeSlot.kickSnareLocked)
        XCTAssertEqual(vm.activeSlot.customKS.kickSteps, expectedKick)
        XCTAssertEqual(vm.activeSlot.customKS.snareSteps, expectedSnare)

        // Unlock -> returns cleanly to drummer-driven Kick & Snare
        vm.toggleKickSnareHybridLock()
        XCTAssertFalse(vm.activeSlot.kickSnareLocked)
        XCTAssertFalse(vm.activeSlot.customKS.kickEnabled)
        XCTAssertFalse(vm.activeSlot.customKS.snareEnabled)
        XCTAssertNil(vm.activeSlot.lockedKickSnareSourceName)
    }

    @MainActor
    func testStandaloneViewModelAndAllViewsRenderWithoutCrashing() {
        let vm = DrumXYViewModel(audioUnit: nil)
        XCTAssertEqual(vm.slots.count, 20)
        XCTAssertEqual(vm.previewGrid.barCount, 4)
        XCTAssertEqual(vm.previewGrid.stepCount, 64)

        // Exercise Regenerate, 4-bar/8-bar switch, custom K/S draw across bars 1..8, Song Mode, MIDI Export
        vm.regeneratePatternVariant()
        vm.cycleCustomKickStep(0)
        vm.cycleCustomSnareStep(60)
        let export4 = vm.currentExportMIDIData()
        XCTAssertGreaterThan(export4.data.count, 40)

        vm.setExportBarCount(8)
        XCTAssertEqual(vm.previewGrid.barCount, 8)
        XCTAssertEqual(vm.previewGrid.stepCount, 128)
        vm.setCustomKickStep(124, level: 3)
        vm.tileFirstTwoBarsCustomKickSnare()
        let export8 = vm.currentExportMIDIData()
        XCTAssertGreaterThan(export8.data.count, export4.data.count)

        vm.setSongModeEnabled(true)
        let songExport = vm.currentSongMIDIData()
        XCTAssertGreaterThan(songExport.data.count, 100)
        vm.setSongModeEnabled(false)

        // Host MainPluginView inside a real UIHostingController and layout all 4 pages (wide + compact AUv3 sizes)
        for size in [CGSize(width: 1024, height: 768), CGSize(width: 560, height: 640)] {
            let window = UIWindow(frame: CGRect(origin: .zero, size: size))
            let host = UIHostingController(rootView: MainPluginView(vm: vm))
            window.rootViewController = host
            window.makeKeyAndVisible()

            for page in DrumXYPage.allCases {
                vm.activePage = page
                host.view.setNeedsLayout()
                host.view.layoutIfNeeded()
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
            }
        }
    }

    @MainActor
    func testAudioUnitInstantiationBindingAndParameters() throws {
        let desc = AudioComponentDescription(
            componentType: FourCharCode("aumi"),
            componentSubType: FourCharCode("dmxy"),
            componentManufacturer: FourCharCode("Mx18"),
            componentFlags: 0,
            componentFlagsMask: 0
        )
        let au = try DrumXYAudioUnit(componentDescription: desc, options: [])
        XCTAssertEqual(au.audioUnitShortName, "DrumXY")
        XCTAssertEqual(au.midiOutputNames, ["DrumXY MIDI Out"])
        XCTAssertEqual(au.inputBusses.count, 0)
        XCTAssertEqual(au.outputBusses.count, 1)

        // Exercise the exact AUv3 bind + parameter read/write + fullState path used inside REM DAW
        let vm = DrumXYViewModel(audioUnit: au)
        au.setParameterValue(0.75, forAddress: DrumXYParamAddress.xyComplexity.rawValue)
        let param = au.parameterTree?.parameter(withAddress: DrumXYParamAddress.xyComplexity.rawValue)
        XCTAssertEqual(param?.value ?? 0, 0.75, accuracy: 0.01)

        vm.setDrummerEnabled(false)
        vm.setDrummerEnabled(true)
        vm.auditionPart(.kick)
        let state = au.fullState
        XCTAssertNotNil(state?["DrumXYStateJSON"])

        try au.allocateRenderResources()
        au.deallocateRenderResources()
    }
}

private extension FourCharCode {
    init(_ string: String) {
        var result: UInt32 = 0
        for byte in string.utf8.prefix(4) {
            result = (result << 8) | UInt32(byte)
        }
        self = result
    }
}
