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

    @MainActor
    func testStandaloneViewModelAndAllViewsRenderWithoutCrashing() {
        let vm = DrumXYViewModel(audioUnit: nil)
        XCTAssertEqual(vm.slots.count, 20)
        XCTAssertFalse(vm.previewGrid.lanes.isEmpty)

        // Exercise Regenerate, custom K/S draw, Song Mode, MIDI Export
        vm.regeneratePatternVariant()
        vm.cycleCustomKickStep(0)
        vm.cycleCustomSnareStep(4)
        let export4 = vm.currentExportMIDIData()
        XCTAssertGreaterThan(export4.data.count, 40)

        vm.exportBarCount = 8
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

    func testAudioUnitInstantiationAndRender() throws {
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
