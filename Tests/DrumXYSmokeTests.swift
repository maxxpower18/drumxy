import XCTest
import SwiftUI
import UIKit
import AudioToolbox
@testable import DrumXY

final class DrumXYSmokeTests: XCTestCase {

    func testPatternLibraryIntegrity() {
        let lib = PatternLibrary.shared
        XCTAssertEqual(DrumGenre.allCases.count, 12)
        XCTAssertEqual(DrummerCatalog.allDrummers.count, 36)
        XCTAssertEqual(lib.totalPatternCount, 720)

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
        song.isEnabled = false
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

        // Host MainPluginView inside a real UIHostingController and layout all 4 pages
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 1024, height: 768))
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
