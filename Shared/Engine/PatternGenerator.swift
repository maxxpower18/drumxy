import Foundation

/// Fast deterministic SplitMix64 PRNG so live playback, sequencer display, and MIDI drag-and-drop match 100%.
public struct SeededRNG {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    public mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    /// Returns uniform Double in [0.0, 1.0).
    public mutating func nextDouble() -> Double {
        Double(nextUInt64() >> 11) * (1.0 / Double(1 << 53))
    }

    /// Returns signed Double in [-1.0, 1.0].
    public mutating func nextSigned() -> Double {
        nextDouble() * 2.0 - 1.0
    }

    public mutating func nextInt(_ upperBound: Int) -> Int {
        guard upperBound > 0 else { return 0 }
        return Int(nextUInt64() % UInt64(upperBound))
    }

    /// Standard-normal Gaussian sample (clamped to [-2.6, 2.6]) for natural bell-curve humanization.
    public mutating func nextGaussian() -> Double {
        let u1 = max(1e-7, nextDouble())
        let u2 = nextDouble()
        let z = sqrt(-2.0 * log(u1)) * cos(2.0 * Double.pi * u2)
        return max(-2.6, min(2.6, z))
    }
}

/// Seamless multi-octave 1/f pink-noise timing & dynamics drift ("One Body, One Clock").
/// Loops cleanly every 32 beats (8 bars) so loops never jump at the bar seam.
private struct CorrelatedGrooveFlow {
    // 4 channels: 0 = whole-kit body clock, 1 = kick limb, 2 = snare/tom limb, 3 = hi-hat/ride limb
    // + 4 velocity flow channels (4..7)
    private let tables: [[Double]] // 8 channels x (32 + 16 + 8 + 4 + 2 = 62 control points)

    init(seed: UInt64) {
        var chs: [[Double]] = []
        chs.reserveCapacity(8)
        for ch in 0..<8 {
            var rng = SeededRNG(seed: seed ^ UInt64((ch + 1) &* 0x9E3779B1))
            var pts: [Double] = []
            pts.reserveCapacity(62)
            for _ in 0..<62 {
                pts.append(rng.nextGaussian())
            }
            chs.append(pts)
        }
        self.tables = chs
    }

    func sample(channel: Int, beat: Double) -> Double {
        let pts = tables[channel & 7]
        let periods: [Int] = [1, 2, 4, 8, 16]
        var sum = 0.0
        var power = 0.0
        var base = 0
        for period in periods {
            let cells = 32 / period
            let scaled = beat / Double(period)
            let idx = Int(floor(scaled))
            var frac = scaled - Double(idx)
            frac = frac * frac * (3.0 - 2.0 * frac) // Smoothstep interpolation
            let i0 = ((idx % cells) + cells) % cells
            let i1 = (i0 + 1) % cells
            let w = (period == 1) ? 0.55 : 1.0
            let interp = pts[base + i0] + (pts[base + i1] - pts[base + i0]) * frac
            sum += w * interp
            power += w * w * 0.74
            base += cells
        }
        return sum / sqrt(power)
    }
}

public struct CompiledTimeline {
    public var events: [DrumXYMIDIEvent]
    public var totalBeats: Double
    public var loopEnabled: Bool
    public var previewGrid: SequencerStepGrid
}

public enum PatternGenerator {

    /// Fast O(1) indexed kit-part table built once per compile to eliminate repeated linear scans.
    private struct IndexedKitTable {
        let configs: [KitPartConfig] // Indexed by Int(part.partIndex)
        let audibleMask: UInt32
        let channel: UInt8

        init(kitMap: KitMap, mutedGroups: Set<DrumPartGroup>) {
            var arr = DrumPartID.allCases.map { KitPartConfig(part: $0) }
            for cfg in kitMap.parts {
                let idx = Int(cfg.part.partIndex)
                if idx < arr.count {
                    arr[idx] = cfg
                }
            }
            var mask: UInt32 = 0
            for idx in 0..<arr.count {
                let cfg = arr[idx]
                if cfg.enabled && cfg.volume > 0.001 && !mutedGroups.contains(cfg.part.group) {
                    mask |= (1 << UInt32(idx))
                }
            }
            self.configs = arr
            self.audibleMask = mask
            self.channel = UInt8(kitMap.midiChannel & 0x0F)
        }

        @inline(__always)
        func isAudible(_ part: DrumPartID) -> Bool {
            (audibleMask & (1 << UInt32(part.partIndex))) != 0
        }

        @inline(__always)
        func config(_ part: DrumPartID) -> KitPartConfig {
            configs[Int(part.partIndex)]
        }
    }

    /// Compiles a Pattern Mode timeline (4 bars = 16 beats, or 8 bars = 32 beats) + full 4-bar/8-bar Sequencer grid.
    public static func compilePattern(slot: PatternSlotState,
                                      kitMap: KitMap,
                                      bars: Int = 4,
                                      tempo: Double = 120.0) -> CompiledTimeline {
        let clampedBars = (bars == 8) ? 8 : max(1, min(8, bars))
        let totalSteps = clampedBars * 16
        let totalBeats = Double(clampedBars) * 4.0

        var events: [DrumXYMIDIEvent] = []
        events.reserveCapacity(clampedBars * 52)

        let pattern = PatternLibrary.shared.pattern(id: slot.patternId)
        let drummer = DrummerCatalog.drummer(id: slot.drummerId)
        let mutated = applyRegenerateVariant(pattern: pattern, slot: slot)
        let kitTable = IndexedKitTable(kitMap: kitMap, mutedGroups: slot.mutedGroups)
        let grooveFlow = CorrelatedGrooveFlow(
            seed: slot.variantSeed ^ UInt64(pattern.indexInGroup &* 97531) ^ UInt64(drummer.indexInGenre &* 31337) ^ 0xBEA75EED
        )

        var gridLanes: [DrumPartGroup: [Int]] = [:]
        for group in DrumPartGroup.allCases {
            gridLanes[group] = Array(repeating: 0, count: totalSteps)
        }
        var fillStepIndices = Set<Int>()

        for bar in 0..<clampedBars {
            let barOriginBeat = Double(bar) * 4.0
            let isBar4 = ((bar + 1) % 4 == 0)
            let isBar8 = ((bar + 1) % 8 == 0)
            let isFinalBar = (bar == clampedBars - 1)

            // Determine fill length in beats for this bar
            var fillBeats = 0.0
            let fillAmt = slot.macros.fillAmount
            if fillAmt > 0.04 {
                if isBar8 || isFinalBar {
                    if fillAmt > 0.78 { fillBeats = 4.0 }
                    else if fillAmt > 0.45 { fillBeats = 2.0 }
                    else if fillAmt > 0.16 { fillBeats = 1.0 }
                } else if isBar4 && fillAmt > 0.22 {
                    if fillAmt > 0.85 { fillBeats = 2.0 }
                    else { fillBeats = 1.0 }
                } else if (bar % 2 == 1) && fillAmt > 0.88 {
                    fillBeats = 1.0
                }
            } else if slot.fillType == .silentStop && isFinalBar {
                // Allow Silent Stop to still create a clean 1-beat drop even at low Fill Amount
                fillBeats = 1.0
            }

            // v1.5.0 Smarter 4/8-Bar Musical Phrasing (engine-only, zero UI bloat):
            // Gives multi-bar loops subtle human forward motion across phrases instead of static bar-copy loops.
            let phrase = musicalPhraseContour(bar: bar, totalBars: clampedBars, intensity: slot.macros.xyIntensity)

            let barEvents = generateBar(
                barIndex: bar,
                globalBarIndex: bar,
                barOriginBeat: barOriginBeat,
                maxTimelineBeat: totalBeats,
                mutated: mutated,
                pattern: pattern,
                drummer: drummer,
                slot: slot,
                kitTable: kitTable,
                grooveFlow: grooveFlow,
                tempo: tempo,
                fillBeats: fillBeats,
                fillComplexityOverride: nil,
                fillTypeOverride: nil,
                complexityBoost: phrase.complexityBoost,
                intensityBoost: phrase.intensityBoost,
                isSongCrescendo: false,
                crescendoHatLift: phrase.hatPickupLift,
                phrasePickupStep14: phrase.pickupOpenHatOnBeat4And,
                forceDownbeatCrash: false,
                suppressDownbeatCrash: false,
                recordToGrid: true,
                gridLanes: &gridLanes,
                fillStepIndices: &fillStepIndices
            )
            events.append(contentsOf: barEvents)
        }

        events.sort { $0.beatPosition < $1.beatPosition }
        applyHiHatChoke(&events)

        return CompiledTimeline(
            events: events,
            totalBeats: totalBeats,
            loopEnabled: true,
            previewGrid: SequencerStepGrid(barCount: clampedBars, lanes: gridLanes, fillStepIndices: fillStepIndices)
        )
    }

    /// Compiles a complete Song Mode timeline with smart section-to-section fill, chorus crash,
    /// per-block Crash overrides, dedicated Suspense Break / Pickup Fill blocks (exact beat lengths),
    /// and dramatic Drop Stop transitions (ONLY active in Song Mode).
    public static func compileSong(slots: [PatternSlotState],
                                   song: SongArrangement,
                                   kitMap: KitMap,
                                   tempo: Double = 120.0) -> CompiledTimeline {
        guard !song.blocks.isEmpty else {
            return compilePattern(slot: slots.first ?? PatternSlotState(index: 0, name: "Intro"),
                                  kitMap: kitMap,
                                  bars: 4,
                                  tempo: tempo)
        }

        let totalSongBeats = max(1.0, song.totalBeats)
        var events: [DrumXYMIDIEvent] = []
        events.reserveCapacity(Int(ceil(totalSongBeats / 4.0)) * 52)

        var dummyGrid: [DrumPartGroup: [Int]] = [:]
        var dummyFillSteps = Set<Int>()
        var currentBeatOrigin = 0.0
        var globalBar = 0

        for blockIdx in 0..<song.blocks.count {
            let block = song.blocks[blockIdx]

            let nextBlock: SongBlock? = {
                if blockIdx + 1 < song.blocks.count {
                    return song.blocks[blockIdx + 1]
                } else if song.loopSong && song.blocks.count > 1 {
                    return song.blocks[0]
                }
                return nil
            }()
            let prevBlock: SongBlock? = (blockIdx > 0) ? song.blocks[blockIdx - 1] : nil

            // --- v1.8.0 DEDICATED SUSPENSE BREAK / PICKUP FILL BLOCK ---
            if block.kind == .breakFill {
                // Borrow drummer/pattern style from incoming section (e.g. Chorus) or previous section
                let refSlotIdx: Int = {
                    if let nb = nextBlock, nb.kind == .pattern { return nb.slotIndex }
                    if let pb = prevBlock, pb.kind == .pattern { return pb.slotIndex }
                    return block.slotIndex
                }()
                let safeIdx = max(0, min(slots.count - 1, refSlotIdx))
                let refSlot = slots[safeIdx]
                let refPattern = PatternLibrary.shared.pattern(id: refSlot.patternId)
                let refDrummer = DrummerCatalog.drummer(id: refSlot.drummerId)
                let kitTable = IndexedKitTable(kitMap: kitMap, mutedGroups: refSlot.mutedGroups)

                let breakEvents = generateBreakFillBlock(
                    block: block,
                    blockIndex: blockIdx,
                    originBeat: currentBeatOrigin,
                    maxTimelineBeat: totalSongBeats,
                    refSlot: refSlot,
                    refPattern: refPattern,
                    refDrummer: refDrummer,
                    kitTable: kitTable,
                    tempo: tempo
                )
                events.append(contentsOf: breakEvents)
                currentBeatOrigin += block.durationBeats
                globalBar += max(1, Int(ceil(block.durationBeats / 4.0)))
                continue
            }

            // --- NORMAL PATTERN SECTION BLOCK ---
            let safeSlotIdx = max(0, min(slots.count - 1, block.slotIndex))
            let slot = slots[safeSlotIdx]
            let pattern = PatternLibrary.shared.pattern(id: slot.patternId)
            let drummer = DrummerCatalog.drummer(id: slot.drummerId)
            let mutated = applyRegenerateVariant(pattern: pattern, slot: slot)
            let kitTable = IndexedKitTable(kitMap: kitMap, mutedGroups: slot.mutedGroups)
            let grooveFlow = CorrelatedGrooveFlow(
                seed: slot.variantSeed ^ UInt64(blockIdx &* 7919) ^ UInt64(drummer.indexInGenre &* 31337) ^ 0x50116F10
            )

            let currentEnergy = block.sectionRole.energyTier
            let nextEnergy = nextBlock?.sectionRole.energyTier ?? max(1, currentEnergy - 1)
            let prevEnergy = prevBlock?.sectionRole.energyTier ?? currentEnergy
            let energyDelta = nextEnergy - currentEnergy

            let prevWasDropStop = (prevBlock?.transitionStyle == .dropStop1Beat || prevBlock?.transitionStyle == .dropStop2Beats)
            let prevWasBigFill = (prevBlock?.transitionStyle == .bigFill)
            let prevWasBreakFill = (prevBlock?.kind == .breakFill)
            let nextIsBreakFill = (nextBlock?.kind == .breakFill)

            let leadingIntoChorus = song.smartTransitions && !nextIsBreakFill && (
                nextBlock?.sectionRole == .chorus ||
                nextBlock?.sectionRole == .solo ||
                energyDelta >= 1
            )
            let droppingEnergy = song.smartTransitions && !nextIsBreakFill && (energyDelta <= -1)
            let enteringBigSection = (song.smartTransitions && (
                block.sectionRole == .chorus ||
                block.sectionRole == .solo ||
                (currentEnergy > prevEnergy)
            )) || prevWasDropStop || prevWasBigFill || prevWasBreakFill

            let enteringQuietSection = song.smartTransitions && !prevWasDropStop && !prevWasBreakFill && (
                block.sectionRole == .breakdown ||
                (block.sectionRole == .verse && prevBlock?.sectionRole == .chorus)
            )

            for localBar in 0..<block.bars {
                let barOriginBeat = currentBeatOrigin + Double(localBar) * 4.0
                let isLastBarOfBlock = (localBar == block.bars - 1)
                let isFirstBarOfBlock = (localBar == 0)
                let isMidPhraseTurn = (!isLastBarOfBlock && (localBar + 1) % 4 == 0)

                var fillBeats = 0.0
                var fillComplexityOverride: Double? = nil
                var fillTypeOverride: FillCharacterOverride? = nil
                var intensityBoost = 0.0
                var complexityBoost = 0.0
                var crescendoHatLift = false

                // Progressive Song-Mode Build / Crescendo swell across all bars of this block!
                var phrasePickupStep14 = false
                if block.crescendo {
                    let denom = Double(max(1, block.bars - 1))
                    let progress = (block.bars > 1) ? (Double(localBar) / denom) : 1.0 // 0.0 (Bar 1) -> 1.0 (Final Bar)
                    intensityBoost += (-0.18 + progress * 0.36) // Smooth -18% -> +18% dynamic swell
                    complexityBoost += progress * 0.16          // Gradually adds rhythmic motion
                    crescendoHatLift = (progress >= 0.65)       // Opens hi-hat progressively into the climax
                } else if block.bars >= 4 {
                    let phrase = musicalPhraseContour(bar: localBar % 8, totalBars: min(8, block.bars), intensity: slot.macros.xyIntensity)
                    intensityBoost += phrase.intensityBoost * 0.75
                    complexityBoost += phrase.complexityBoost * 0.75
                    phrasePickupStep14 = phrase.pickupOpenHatOnBeat4And
                }

                if isLastBarOfBlock {
                    switch block.transitionStyle {
                    case .dropStop1Beat:
                        fillBeats = 1.0
                        fillTypeOverride = .silentStop
                    case .dropStop2Beats:
                        fillBeats = 2.0
                        fillTypeOverride = .silentStop
                    case .bigFill:
                        fillBeats = (energyDelta >= 2 || nextBlock?.sectionRole == .chorus) ? 4.0 : 2.0
                        fillComplexityOverride = min(1.0, max(0.62, slot.macros.fillComplexity + 0.28))
                        intensityBoost += 0.14
                    case .turnaround:
                        fillBeats = 1.0
                        fillComplexityOverride = max(0.32, slot.macros.fillComplexity)
                    case .direct:
                        fillBeats = 0.0
                    case .auto:
                        if nextIsBreakFill {
                            // Clean cutoff right into the dedicated Break / Fill block!
                            fillBeats = 0.0
                        } else if song.smartTransitions {
                            if leadingIntoChorus {
                                let bigJump = (energyDelta >= 2) || (block.sectionRole == .preChorus && nextBlock?.sectionRole == .chorus)
                                fillBeats = bigJump ? 4.0 : 2.0
                                fillComplexityOverride = min(1.0, max(0.58, slot.macros.fillComplexity + (bigJump ? 0.30 : 0.20)))
                                intensityBoost += bigJump ? 0.16 : 0.10
                            } else if droppingEnergy {
                                fillBeats = (slot.macros.fillAmount > 0.25) ? 1.5 : 1.0
                                fillComplexityOverride = max(0.25, slot.macros.fillComplexity * 0.78)
                                intensityBoost -= 0.05
                            } else if block.sectionRole == .outro && nextBlock == nil {
                                fillBeats = 2.0
                                fillComplexityOverride = min(0.85, slot.macros.fillComplexity + 0.1)
                            } else if slot.macros.fillAmount > 0.12 {
                                fillBeats = (slot.macros.fillAmount > 0.65) ? 2.0 : 1.0
                            }
                        }
                    }
                } else if isMidPhraseTurn && slot.macros.fillAmount > 0.24 {
                    fillBeats = (slot.macros.fillAmount > 0.80) ? 2.0 : 1.0
                }

                // v1.8.0 Full Per-Block Crash Control
                var slotForBar = slot
                var forceCrash = false
                var suppressCrash = false
                switch block.crashMode {
                case .off:
                    slotForBar.crashPlacement = .off
                    forceCrash = false
                    suppressCrash = true
                case .beat1:
                    slotForBar.crashPlacement = .bar1
                    forceCrash = isFirstBarOfBlock
                    suppressCrash = false
                case .every4Bars:
                    slotForBar.crashPlacement = .every4
                    forceCrash = (localBar % 4 == 0)
                    suppressCrash = false
                case .every2Bars:
                    slotForBar.crashPlacement = .every2
                    forceCrash = (localBar % 2 == 0)
                    suppressCrash = false
                case .auto:
                    forceCrash = isFirstBarOfBlock && (
                        enteringBigSection ||
                        (globalBar == 0 && slot.macros.xyIntensity > 0.5 && slot.crashPlacement != .off)
                    )
                    suppressCrash = isFirstBarOfBlock && enteringQuietSection
                }

                let barEvents = generateBar(
                    barIndex: localBar,
                    globalBarIndex: globalBar,
                    barOriginBeat: barOriginBeat,
                    maxTimelineBeat: totalSongBeats,
                    mutated: mutated,
                    pattern: pattern,
                    drummer: drummer,
                    slot: slotForBar,
                    kitTable: kitTable,
                    grooveFlow: grooveFlow,
                    tempo: tempo,
                    fillBeats: fillBeats,
                    fillComplexityOverride: fillComplexityOverride,
                    fillTypeOverride: fillTypeOverride,
                    complexityBoost: complexityBoost,
                    intensityBoost: intensityBoost,
                    isSongCrescendo: block.crescendo,
                    crescendoHatLift: crescendoHatLift,
                    phrasePickupStep14: phrasePickupStep14,
                    forceDownbeatCrash: forceCrash,
                    suppressDownbeatCrash: suppressCrash,
                    recordToGrid: false,
                    gridLanes: &dummyGrid,
                    fillStepIndices: &dummyFillSteps
                )
                events.append(contentsOf: barEvents)
                globalBar += 1
            }

            currentBeatOrigin += block.durationBeats
        }

        events.sort { $0.beatPosition < $1.beatPosition }
        applyHiHatChoke(&events)

        return CompiledTimeline(
            events: events,
            totalBeats: totalSongBeats,
            loopEnabled: song.loopSong,
            previewGrid: .empty
        )
    }

    // MARK: - v1.8.0 Suspense Break / Pickup Fill Block Synthesizer (exact beat length)
    private static func generateBreakFillBlock(block: SongBlock,
                                               blockIndex: Int,
                                               originBeat: Double,
                                               maxTimelineBeat: Double,
                                               refSlot: PatternSlotState,
                                               refPattern: DrumPatternDefinition,
                                               refDrummer: DrummerProfile,
                                               kitTable: IndexedKitTable,
                                               tempo: Double) -> [DrumXYMIDIEvent] {
        var out: [DrumXYMIDIEvent] = []
        let durBeats = block.durationBeats
        let requestedFillBeats = Double(block.breakPickupFill.rawValue)
        let effectiveFillBeats = min(durBeats, requestedFillBeats)
        let fillStartBeatOffset = durBeats - effectiveFillBeats
        let channel = kitTable.channel
        let upperBeat = max(0.0, maxTimelineBeat - 0.002)
        let beatsPerMs = (tempo / 60.0) / 1000.0
        let tempoScale = max(0.70, min(1.30, sqrt(120.0 / max(40.0, tempo))))
        let isElectronic = refPattern.genre.isElectronicLeaning
        let swingAmt = refSlot.macros.swing
        let humanizeAmt = refSlot.macros.humanize

        var fillRng = SeededRNG(seed: UInt64(blockIndex &* 2654435761) ^ refSlot.variantSeed ^ 0xB4EA4F11)
        var humanizeRng = SeededRNG(seed: UInt64(blockIndex &* 97531) ^ 0x517CC1B727220A95)

        // 1. Optional Beat-1 Stop Hit (Kick + choked Crash) when silence precedes the pickup fill
        if block.breakEntry == .stopHit && fillStartBeatOffset >= 0.5 {
            if kitTable.isAudible(.kick) {
                let kCfg = kitTable.config(.kick)
                out.append(DrumXYMIDIEvent(
                    beatPosition: min(upperBeat, originBeat),
                    durationBeats: 0.16,
                    note: UInt8(kCfg.midiNote & 0x7F),
                    velocity: kCfg.mappedVelocity(from: 114),
                    channel: channel,
                    partIndex: DrumPartID.kick.partIndex
                ))
            }
            if kitTable.isAudible(.crash) {
                let cCfg = kitTable.config(.crash)
                out.append(DrumXYMIDIEvent(
                    beatPosition: min(upperBeat, originBeat),
                    durationBeats: 0.32, // Choked stop crash before dead air
                    note: UInt8(cCfg.midiNote & 0x7F),
                    velocity: cCfg.mappedVelocity(from: 112),
                    channel: channel,
                    partIndex: DrumPartID.crash.partIndex
                ))
            }
        }

        // 2. Pickup Fill ONLY in the final `effectiveFillBeats` leading straight into the next section!
        guard effectiveFillBeats > 0.05 else { return out }

        let fillSteps = max(1, min(16, Int((effectiveFillBeats * 4.0).rounded())))
        let startStep = 16 - fillSteps
        let fillOriginBeat = originBeat + fillStartBeatOffset
        let fillComp = max(0.45, refSlot.macros.fillComplexity)
        let velScale = 0.86 + refSlot.macros.xyIntensity * 0.24
        let effectiveStyle: FillCharacterOverride = (block.breakFillStyle == .silentStop) ? .auto : block.breakFillStyle

        generateFill(
            startStep: startStep,
            fillStyle: refPattern.fillStyle,
            fillOverride: effectiveStyle,
            complexity: fillComp,
            velScale: velScale,
            isElectronic: isElectronic,
            drummer: refDrummer,
            rng: &fillRng,
            emit: { part, stepPos, rawVel, addFlam in
                guard kitTable.isAudible(part) else { return }
                let cfg = kitTable.config(part)

                let relativeSteps = stepPos - Double(startStep)
                var beatOffset = relativeSteps * 0.25

                if swingAmt > 0.001 {
                    let stepInt = Int(stepPos.rounded())
                    if abs(stepPos - Double(stepInt)) < 0.02 && stepInt % 2 == 1 {
                        beatOffset += swingAmt * (1.0 / 12.0) * 0.85
                    }
                }

                var vel = Double(rawVel)
                if humanizeAmt > 0.001 {
                    let eScale = isElectronic ? 0.30 : 1.0
                    let msShift = humanizeRng.nextGaussian() * 3.8 * humanizeAmt * eScale * tempoScale
                    beatOffset += msShift * beatsPerMs
                    vel += humanizeRng.nextGaussian() * 5.0 * humanizeAmt * eScale
                }

                let finalBeat = min(upperBeat, max(originBeat, fillOriginBeat + beatOffset))
                let clampedVel = max(1, min(127, Int(vel.rounded())))
                let mappedVel = cfg.mappedVelocity(from: clampedVel)

                if addFlam && refSlot.flamsEnabled && part == .snare && finalBeat > fillOriginBeat + 0.03 {
                    let flamOffset = (23.0 + humanizeRng.nextDouble() * 5.0) * tempoScale * beatsPerMs
                    let graceBeat = max(fillOriginBeat, finalBeat - flamOffset)
                    out.append(DrumXYMIDIEvent(
                        beatPosition: graceBeat,
                        durationBeats: min(0.06, flamOffset),
                        note: UInt8(cfg.midiNote & 0x7F),
                        velocity: cfg.mappedVelocity(from: max(18, Int(Double(clampedVel) * 0.42))),
                        channel: channel,
                        partIndex: part.partIndex
                    ))
                }

                out.append(DrumXYMIDIEvent(
                    beatPosition: finalBeat,
                    durationBeats: 0.12,
                    note: UInt8(cfg.midiNote & 0x7F),
                    velocity: mappedVel,
                    channel: channel,
                    partIndex: part.partIndex
                ))
            }
        )

        return out
    }

    // MARK: - v1.5.0 Smarter 4/8-Bar Musical Phrasing Contour
    private struct PhraseContour {
        let intensityBoost: Double
        let complexityBoost: Double
        let hatPickupLift: Bool
        let pickupOpenHatOnBeat4And: Bool
    }

    private static func musicalPhraseContour(bar: Int, totalBars: Int, intensity: Double) -> PhraseContour {
        guard totalBars >= 4 else {
            return PhraseContour(intensityBoost: 0.0, complexityBoost: 0.0, hatPickupLift: false, pickupOpenHatOnBeat4And: false)
        }
        // Subtle human breath arc: keeps the chosen groove faithful across all 8 bars while breathing naturally.
        if totalBars >= 8 {
            switch bar % 8 {
            case 0: return PhraseContour(intensityBoost: 0.012, complexityBoost: 0.00, hatPickupLift: false, pickupOpenHatOnBeat4And: false)
            case 1: return PhraseContour(intensityBoost: -0.015, complexityBoost: 0.00, hatPickupLift: false, pickupOpenHatOnBeat4And: false)
            case 2: return PhraseContour(intensityBoost: -0.005, complexityBoost: 0.00, hatPickupLift: false, pickupOpenHatOnBeat4And: intensity > 0.45)
            case 3: return PhraseContour(intensityBoost: 0.010, complexityBoost: 0.01, hatPickupLift: false, pickupOpenHatOnBeat4And: false)
            case 4: return PhraseContour(intensityBoost: 0.008, complexityBoost: 0.00, hatPickupLift: false, pickupOpenHatOnBeat4And: false)
            case 5: return PhraseContour(intensityBoost: -0.010, complexityBoost: 0.00, hatPickupLift: false, pickupOpenHatOnBeat4And: false)
            case 6: return PhraseContour(intensityBoost: 0.016, complexityBoost: 0.01, hatPickupLift: false, pickupOpenHatOnBeat4And: intensity > 0.40)
            default: return PhraseContour(intensityBoost: 0.032, complexityBoost: 0.015, hatPickupLift: false, pickupOpenHatOnBeat4And: false)
            }
        } else {
            switch bar % 4 {
            case 0: return PhraseContour(intensityBoost: 0.012, complexityBoost: 0.00, hatPickupLift: false, pickupOpenHatOnBeat4And: false)
            case 1: return PhraseContour(intensityBoost: -0.015, complexityBoost: 0.00, hatPickupLift: false, pickupOpenHatOnBeat4And: false)
            case 2: return PhraseContour(intensityBoost: 0.008, complexityBoost: 0.00, hatPickupLift: false, pickupOpenHatOnBeat4And: intensity > 0.45)
            default: return PhraseContour(intensityBoost: 0.025, complexityBoost: 0.01, hatPickupLift: false, pickupOpenHatOnBeat4And: false)
            }
        }
    }

    // MARK: - Hi-Hat Choke Post-Pass (Open Hi-Hat cleanly truncates before next Closed/Pedal hit)
    private static func applyHiHatChoke(_ events: inout [DrumXYMIDIEvent]) {
        let openIdx = DrumPartID.hatOpen.partIndex
        let closedIdx = DrumPartID.hatClosed.partIndex
        let pedalIdx = DrumPartID.hatPedal.partIndex
        let count = events.count
        guard count > 1 else { return }

        for i in 0..<count where events[i].partIndex == openIdx {
            let start = events[i].beatPosition
            let end = start + events[i].durationBeats
            var j = i + 1
            while j < count && events[j].beatPosition < end {
                let p = events[j].partIndex
                if p == closedIdx || p == pedalIdx {
                    let chokeDur = max(0.04, events[j].beatPosition - start - 0.015)
                    events[i].durationBeats = min(events[i].durationBeats, chokeDur)
                    break
                }
                j += 1
            }
        }
    }

    // MARK: - Right/Left Hand Natural Velocity Contour (eliminates robotic sampler machine-gunning)
    private static func handVelocityContour(stepInBar: Int, isElectronic: Bool) -> Double {
        let mod4 = stepInBar & 3
        if isElectronic {
            switch mod4 {
            case 0: return 1.03
            case 2: return 0.90
            default: return 0.78
            }
        } else {
            switch mod4 {
            case 0: return 1.05  // Downbeat strong hand
            case 2: return 0.85  // Upbeat 8th
            case 1: return 0.64  // Weak left-hand 16th ("e")
            default: return 0.71 // Pickup 16th ("a")
            }
        }
    }

    // MARK: - Time Feel Mapping (½x Half-Time, 1x Normal, 2x Double-Time)
    private static func mappedPatternStep(barIndex: Int, stepInBar: Int, timeFeel: TimeFeelMode) -> Int? {
        switch timeFeel {
        case .normal:
            return (barIndex % 2) * 16 + stepInBar
        case .halfTime:
            // Stretch pattern 2x across 4 bars: snare on beats 2 & 4 naturally lands on Beat 3!
            guard stepInBar % 2 == 0 else { return nil }
            let stretched = (barIndex % 4) * 8 + (stepInBar / 2)
            return stretched % 32
        case .doubleTime:
            // Compress pattern 2x: energetic double-time punk/metal/DnB drive
            return (stepInBar * 2) % 32
        }
    }

    // MARK: - Regenerate Variant Mutator (Requirement 5)
    private struct MutatedPattern {
        var kickSteps: [Int]
        var snareSteps: [Int]
        var tomHighSteps: [Int]
        var tomMidSteps: [Int]
        var tomFloorSteps: [Int]
        var crashSteps: [Int]
        var hatMode: HatMode
        var hatAccentMask: [Int]
    }

    private static func applyRegenerateVariant(pattern: DrumPatternDefinition,
                                               slot: PatternSlotState) -> MutatedPattern {
        var k = pattern.kickSteps
        var s = pattern.snareSteps
        var th = pattern.tomHighSteps
        var tm = pattern.tomMidSteps
        var tf = pattern.tomFloorSteps
        let cr = pattern.crashSteps
        var hatMode = pattern.hatMode
        var hatMask = Array(repeating: 0, count: 32)

        guard slot.variantSeed != 0 else {
            return MutatedPattern(kickSteps: k, snareSteps: s, tomHighSteps: th, tomMidSteps: tm,
                                  tomFloorSteps: tf, crashSteps: cr, hatMode: hatMode, hatAccentMask: hatMask)
        }

        var rng = SeededRNG(seed: slot.variantSeed ^ 0xA5A5F0F012345678)

        let hatRoll = rng.nextDouble()
        if hatRoll < 0.25 && hatMode == .eighth { hatMode = .eighthAccent }
        else if hatRoll < 0.45 && hatMode == .eighthAccent { hatMode = .sixteenth }
        else if hatRoll < 0.60 && hatMode == .sixteenth { hatMode = .sixteenthPush }
        else if hatRoll < 0.72 && (hatMode == .eighth || hatMode == .eighthAccent) { hatMode = .offbeatOpen }

        for step in 0..<32 {
            let r = rng.nextDouble()
            if step % 4 == 2 && r < 0.24 { hatMask[step] = 2 }
            else if step % 2 == 1 && r < 0.18 { hatMask[step] = 1 }
            else if step % 4 == 3 && r < 0.14 { hatMask[step] = 3 }
            else if step % 4 == 2 && r > 0.90 { hatMask[step] = 4 }
        }

        for step in 0..<32 where s[step] == 1 {
            if rng.nextDouble() < 0.45 { s[step] = 0 }
        }
        let ghostCandidates = [1, 3, 6, 7, 9, 11, 14, 15, 17, 19, 22, 23, 25, 27, 30, 31]
        for _ in 0..<(2 + rng.nextInt(5)) {
            let step = ghostCandidates[rng.nextInt(ghostCandidates.count)]
            if s[step] == 0 && k[step] < 3 { s[step] = 1 }
        }

        for step in 0..<32 where k[step] == 1 {
            if rng.nextDouble() < 0.50 { k[step] = 0 }
        }
        let kickGhostCandidates = [2, 3, 6, 7, 10, 11, 14, 15, 18, 19, 22, 23, 26, 27, 30, 31]
        for _ in 0..<(1 + rng.nextInt(4)) {
            let step = kickGhostCandidates[rng.nextInt(kickGhostCandidates.count)]
            if k[step] == 0 && s[step] < 3 { k[step] = 1 }
        }

        for step in 0..<32 {
            if th[step] == 1 { th[step] = 0 }
            if tm[step] == 1 { tm[step] = 0 }
        }
        let tomSpots = [14, 15, 28, 29, 30, 31]
        for _ in 0..<(1 + rng.nextInt(3)) {
            let step = tomSpots[rng.nextInt(tomSpots.count)]
            let which = rng.nextInt(3)
            if which == 0 { th[step] = max(th[step], 2) }
            else if which == 1 { tm[step] = max(tm[step], 2) }
            else { tf[step] = max(tf[step], 2) }
        }

        return MutatedPattern(kickSteps: k, snareSteps: s, tomHighSteps: th, tomMidSteps: tm,
                              tomFloorSteps: tf, crashSteps: cr, hatMode: hatMode, hatAccentMask: hatMask)
    }

    // MARK: - Single Bar Event Synthesis
    private static func generateBar(barIndex: Int,
                                    globalBarIndex: Int,
                                    barOriginBeat: Double,
                                    maxTimelineBeat: Double,
                                    mutated: MutatedPattern,
                                    pattern: DrumPatternDefinition,
                                    drummer: DrummerProfile,
                                    slot: PatternSlotState,
                                    kitTable: IndexedKitTable,
                                    grooveFlow: CorrelatedGrooveFlow,
                                    tempo: Double,
                                    fillBeats: Double,
                                    fillComplexityOverride: Double?,
                                    fillTypeOverride: FillCharacterOverride?,
                                    complexityBoost: Double,
                                    intensityBoost: Double,
                                    isSongCrescendo: Bool = false,
                                    crescendoHatLift: Bool,
                                    phrasePickupStep14: Bool = false,
                                    forceDownbeatCrash: Bool,
                                    suppressDownbeatCrash: Bool,
                                    recordToGrid: Bool,
                                    gridLanes: inout [DrumPartGroup: [Int]],
                                    fillStepIndices: inout Set<Int>) -> [DrumXYMIDIEvent] {
        var out: [DrumXYMIDIEvent] = []
        out.reserveCapacity(68)

        let m = slot.macros
        let x = max(0.0, min(1.0, m.xyComplexity + complexityBoost))
        let y = max(0.0, min(1.0, m.xyIntensity + intensityBoost))
        let ghostAmt = m.ghostNotes
        let swingAmt = m.swing
        let humanizeAmt = m.humanize
        let fillComp = fillComplexityOverride ?? m.fillComplexity
        let effectiveFillType = fillTypeOverride ?? slot.fillType
        let isElectronic = pattern.genre.isElectronicLeaning

        let barSeed: UInt64 = slot.variantSeed
            ^ UInt64(globalBarIndex &* 2654435761)
            ^ UInt64(pattern.indexInGroup &* 97531)
            ^ UInt64(drummer.indexInGenre &* 31337)
        var grooveRng = SeededRNG(seed: barSeed)
        var humanizeRng = SeededRNG(seed: barSeed ^ 0x517CC1B727220A95)
        var cymbalRng = SeededRNG(seed: barSeed ^ 0x94D049BB133111EB)
        var fillRng = SeededRNG(seed: barSeed ^ 0xBF58476D1CE4E5B9)

        let fillStartStep: Int = (fillBeats > 0.05) ? max(0, 16 - Int((fillBeats * 4.0).rounded())) : 16
        let channel = kitTable.channel
        let beatsPerMs = (tempo / 60.0) / 1000.0
        let tempoScale = max(0.70, min(1.30, sqrt(120.0 / max(40.0, tempo))))
        let electronicScale = isElectronic ? 0.32 : 1.0

        // Acoustic limb trackers for realistic consecutive-hit attenuation & anti-machine-gunning
        var lastSnareBeat = -9.0
        var lastHandBeat = -9.0
        var lastVelocityByPart = Array(repeating: -1, count: DrumPartID.allCases.count)
        var crashFiredOnBarDownbeat = false

        // Record fill / silent-stop zone indices for Sequencer visual highlight
        if recordToGrid && fillStartStep < 16 {
            for s in fillStartStep..<16 {
                fillStepIndices.insert(barIndex * 16 + s)
            }
        }

        func appendHit(part: DrumPartID,
                       stepInBar: Double,
                       rawVelocity: Int,
                       isGhostTap: Bool = false,
                       isPrimaryBackbone: Bool = false,
                       durationBeats: Double = 0.14,
                       applySwing: Bool = true,
                       addFlamGrace: Bool = false,
                       recordStepIndex: Int? = nil) {
            guard kitTable.isAudible(part) else { return }
            let cfg = kitTable.config(part)

            var beatOffset = stepInBar * 0.25
            if applySwing && swingAmt > 0.001 {
                let stepInt = Int(stepInBar.rounded())
                if abs(stepInBar - Double(stepInt)) < 0.02 {
                    if stepInt % 2 == 1 {
                        beatOffset += swingAmt * (1.0 / 12.0) * 0.85
                    } else if (stepInt % 4 == 2) && (pattern.hatMode == .eighth || pattern.hatMode == .eighthAccent || pattern.hatMode == .looseWash || pattern.hatMode == .rideEighth) && swingAmt > 0.20 {
                        beatOffset += (swingAmt - 0.20) * (1.0 / 8.0) * 0.65
                    }
                }
            }

            let absBeat = barOriginBeat + beatOffset
            let limb: Int = {
                switch part {
                case .kick: return 1
                case .snare, .tomHigh, .tomMid, .tomLow: return 2
                default: return 3
                }
            }()

            // 1. Acoustic velocity physics:
            // Primary Kick & Snare backbone hits stay ROCK SOLID for pop/rock/synthpop/metal OneShot2 multi-sample consistency
            // (zero 1/f drift, zero 8-bar swell drift, zero Beat-4/double-kick drop; strictly <= ±1–2 MIDI round-robin micro-variance).
            var normVel = max(0.08, min(1.18, Double(rawVelocity) / 127.0))

            if !isPrimaryBackbone {
                if part == .snare {
                    if isGhostTap && (absBeat - lastSnareBeat) < 0.28 { normVel *= 0.88 } // Ghost rebound after backbeat
                    lastSnareBeat = absBeat
                } else if part == .hatClosed || part == .hatOpen || part == .ride {
                    if (absBeat - lastHandBeat) > 0.01 && (absBeat - lastHandBeat) < 0.27 { normVel *= 0.95 }
                    lastHandBeat = absBeat
                }
            } else if part == .snare {
                lastSnareBeat = absBeat
            }

            // Use base XY Intensity (m.xyIntensity) on rock-solid primary Kick/Snare unless Song Mode Build/Crescendo is active!
            let effectiveY = (isPrimaryBackbone && !isSongCrescendo) ? m.xyIntensity : y

            // Asymmetric XY Intensity scaling: quiet playing pulls accents down smoothly; loud lifts cleanly with soft tanh ceiling
            let weight = max(0.0, min(1.0, (normVel - 0.26) / 0.62))
            if effectiveY <= 0.62 {
                let lowScale = 0.74 - 0.30 * weight
                normVel *= lowScale + (1.0 - lowScale) * pow(effectiveY / 0.62, 0.92)
            } else {
                let hiScale = isGhostTap ? 1.07 : (1.24 - 0.09 * weight)
                normVel *= 1.0 + (hiScale - 1.0) * ((effectiveY - 0.62) / 0.38)
            }

            // Velocity humanization: rock-solid ±1..2 MIDI on primary Kick & Snare; full expressive 1/f flow on hats/toms/ghosts
            let gv = humanizeRng.nextGaussian()
            if humanizeAmt > 0.001 {
                if isPrimaryBackbone {
                    // Tight ±0.9% micro-variance keeps OneShot2 locked inside the exact same punch velocity layer
                    normVel *= 1.0 + humanizeAmt * electronicScale * (0.009 * gv)
                } else {
                    let spread = isGhostTap ? 0.095 : 0.036
                    let flowV = 0.024 * grooveFlow.sample(channel: 4, beat: absBeat)
                        + 0.018 * grooveFlow.sample(channel: 4 + limb, beat: absBeat)
                    normVel *= 1.0 + humanizeAmt * electronicScale * (spread * gv + flowV)
                }
            }

            // Soft tanh ceiling above 0.84 preserves dynamic headroom instead of clipping flat at 127
            if normVel > 0.84 {
                normVel = 0.84 + 0.155 * tanh((normVel - 0.84) / 0.21)
            }

            var clampedRawVel = max(1, min(127, Int((max(0.05, min(1.0, normVel)) * 127.0).rounded())))

            // Anti-machine-gun: ±1 velocity nudge so OneShot2 round-robins stay fresh without crossing velocity layers
            let pIdx = Int(part.partIndex)
            if humanizeAmt > 0.05 && !isElectronic && clampedRawVel == lastVelocityByPart[pIdx] && clampedRawVel > 4 {
                clampedRawVel += (gv >= 0 && clampedRawVel < 126) ? 1 : -1
            }
            lastVelocityByPart[pIdx] = clampedRawVel

            // 2. Correlated "One Body, One Clock" timing drift + per-limb pocket seating
            if humanizeAmt > 0.001 {
                let gt = humanizeRng.nextGaussian()
                let limbPocketMs: Double = {
                    if isElectronic { return 0.0 }
                    switch part {
                    case .kick: return drummer.traits.timingBiasMs * 0.20
                    case .snare: return drummer.traits.timingBiasMs * 0.70 + (isGhostTap ? 1.8 : 0.0)
                    default: return drummer.traits.timingBiasMs * 0.45
                    }
                }()
                let looseMs = (isPrimaryBackbone ? 3.4 : 4.8) * humanizeAmt * electronicScale * tempoScale
                let bodyDrift = grooveFlow.sample(channel: 0, beat: absBeat)
                let limbDrift = grooveFlow.sample(channel: limb, beat: absBeat)
                let msShift = limbPocketMs * (0.45 + 0.55 * humanizeAmt) * tempoScale
                    + looseMs * (0.85 * bodyDrift + 0.24 * limbDrift + 0.28 * gt)
                let clampedMs = max(-30.0, min(30.0, msShift))
                beatOffset += clampedMs * beatsPerMs
            }

            let upperBeat = max(0.0, maxTimelineBeat - 0.002)
            let finalBeat = min(upperBeat, max(0.0, barOriginBeat + beatOffset))
            let mappedVel = cfg.mappedVelocity(from: clampedRawVel)

            // Optional true 22-28ms acoustic snare flam grace note right before main hit!
            if addFlamGrace && slot.flamsEnabled && part == .snare && finalBeat > 0.03 {
                let flamOffsetBeats = (23.0 + humanizeRng.nextDouble() * 5.0) * tempoScale * beatsPerMs
                let graceBeat = max(0.0, finalBeat - flamOffsetBeats)
                let graceVel = cfg.mappedVelocity(from: max(18, Int(Double(clampedRawVel) * 0.42)))
                out.append(DrumXYMIDIEvent(
                    beatPosition: graceBeat,
                    durationBeats: min(0.06, flamOffsetBeats),
                    note: UInt8(cfg.midiNote & 0x7F),
                    velocity: graceVel,
                    channel: channel,
                    partIndex: part.partIndex
                ))
            }

            out.append(DrumXYMIDIEvent(
                beatPosition: finalBeat,
                durationBeats: durationBeats,
                note: UInt8(cfg.midiNote & 0x7F),
                velocity: mappedVel,
                channel: channel,
                partIndex: part.partIndex
            ))

            if recordToGrid, let sIdx = recordStepIndex {
                let gridStep = barIndex * 16 + sIdx
                if var lane = gridLanes[part.group], gridStep >= 0 && gridStep < lane.count {
                    lane[gridStep] = max(lane[gridStep], Int(mappedVel))
                    gridLanes[part.group] = lane
                }
            }
        }

        // Base neutral scale (intensity is now shaped musically inside appendHit via asymmetric Y + tanh)
        let velScale = 1.0 + intensityBoost * 0.85

        // Detect two-handed fast 16th-note hi-hat playing (>= 98 BPM) so right hand naturally lifts off hat on loud backbeat
        let isTwoHandedSixteenthHats = !isElectronic
            && tempo >= 98.0
            && (slot.handRate == .sixteenth || (slot.handRate == .auto && (mutated.hatMode == .sixteenth || mutated.hatMode == .sixteenthPush)))
            && (slot.leadHand == .auto || slot.leadHand == .hatClosed || slot.leadHand == .hatOpen)

        // 1. Main groove steps (up to fillStartStep)
        for stepInBar in 0..<fillStartStep {
            let mappedStep = mappedPatternStep(barIndex: barIndex, stepInBar: stepInBar, timeFeel: slot.timeFeel)
            let customStep = (barIndex * 16 + stepInBar) % CustomKickSnareOverride.maxSteps
            let fallbackPatStep = (barIndex % 2) * 16 + stepInBar

            // --- KICK ---
            let kickLevel: Int
            if slot.customKS.kickEnabled {
                kickLevel = slot.customKS.kickSteps[customStep]
            } else if let patStep = mappedStep {
                var lvl = mutated.kickSteps[patStep]
                if x < 0.28 && lvl == 1 { lvl = 0 }
                if x < 0.16 && lvl == 2 && stepInBar != 0 { lvl = 0 }
                if x > 0.72 && lvl == 0 && (stepInBar == 10 || stepInBar == 14) && grooveRng.nextDouble() < (x - 0.65) * 0.9 * (0.4 + drummer.traits.doubleKickAffinity) {
                    lvl = 2
                }
                if x > 0.84 && lvl == 0 && (stepInBar == 3 || stepInBar == 11) && grooveRng.nextDouble() < drummer.traits.doubleKickAffinity * 0.6 {
                    lvl = 1
                }
                kickLevel = lvl
            } else {
                kickLevel = 0
            }

            // Rock-solid backbone scale: primary Kick & Snare stay locked at 1.0 unless Song Mode Build/Crescendo is active!
            let backboneVelScale = isSongCrescendo ? velScale : 1.0

            if kickLevel > 0 {
                let isPrimaryKick = (kickLevel >= 2)
                let baseVel: Int
                if kickLevel == 3 { baseVel = 116 }
                else if kickLevel == 2 { baseVel = slot.customKS.kickEnabled ? 96 : 114 }
                else { baseVel = 68 }
                appendHit(part: .kick,
                          stepInBar: Double(stepInBar),
                          rawVelocity: Int(Double(baseVel) * (isPrimaryKick ? backboneVelScale : velScale)),
                          isGhostTap: kickLevel == 1,
                          isPrimaryBackbone: isPrimaryKick,
                          recordStepIndex: stepInBar)
            }

            // --- SNARE ---
            let snareLevel: Int
            if slot.customKS.snareEnabled {
                snareLevel = slot.customKS.snareSteps[customStep]
            } else if let patStep = mappedStep {
                var lvl = mutated.snareSteps[patStep]
                if lvl == 1 {
                    if ghostAmt < 0.08 {
                        lvl = 0
                    } else if grooveRng.nextDouble() > (ghostAmt * 0.85 + drummer.traits.ghostAffinity * 0.35) {
                        lvl = 0
                    }
                } else if lvl == 0 && ghostAmt > 0.30 {
                    let isGhostPocket = (stepInBar == 3 || stepInBar == 7 || stepInBar == 9 || stepInBar == 11 || stepInBar == 15)
                    if isGhostPocket && kickLevel < 3 {
                        let prob = (ghostAmt - 0.25) * (0.28 + drummer.traits.ghostAffinity * 0.38) * (0.6 + x * 0.6)
                        if grooveRng.nextDouble() < prob {
                            lvl = 1
                        }
                    }
                }
                snareLevel = lvl
            } else {
                // Allow gentle ghost notes on half-time off-16ths if Ghost Notes macro is high
                if slot.timeFeel == .halfTime && ghostAmt > 0.42 && (stepInBar == 7 || stepInBar == 11 || stepInBar == 15) && grooveRng.nextDouble() < (ghostAmt - 0.35) * 0.45 {
                    snareLevel = 1
                } else {
                    snareLevel = 0
                }
            }

            if snareLevel > 0 {
                let isPrimarySnare = (snareLevel >= 2)
                let baseVel: Int
                if snareLevel == 3 { baseVel = 114 }
                else if snareLevel == 2 { baseVel = slot.customKS.snareEnabled ? 94 : 112 }
                else { baseVel = Int(30.0 + ghostAmt * 32.0) }
                // Tasteful natural snare flam on climactic backbeats in acoustic styles when intensity is high
                let shouldFlam = (snareLevel == 3)
                    && !isElectronic
                    && (y > 0.72)
                    && (stepInBar == 12 || (slot.timeFeel == .halfTime && stepInBar == 8))
                    && (grooveRng.nextDouble() < 0.28)
                appendHit(part: .snare,
                          stepInBar: Double(stepInBar),
                          rawVelocity: Int(Double(baseVel) * (isPrimarySnare ? backboneVelScale : velScale)),
                          isGhostTap: snareLevel == 1,
                          isPrimaryBackbone: isPrimarySnare,
                          addFlamGrace: shouldFlam,
                          recordStepIndex: stepInBar)
            }

            // --- CRASH (Evaluate before lead hand so crashing hand naturally skips immediate step-1 hat!) ---
            let crashHit = shouldFireCrash(
                stepInBar: stepInBar,
                barIndex: barIndex,
                patCrashLevel: mutated.crashSteps[mappedStep ?? fallbackPatStep],
                placement: slot.crashPlacement,
                y: y,
                forceDownbeatCrash: forceDownbeatCrash,
                suppressDownbeatCrash: suppressDownbeatCrash
            )
            if crashHit {
                if stepInBar == 0 { crashFiredOnBarDownbeat = true }
                let crashVel = Int(Double(forceDownbeatCrash ? 116 : 104) * velScale)
                appendHit(part: .crash, stepInBar: Double(stepInBar), rawVelocity: crashVel, durationBeats: 0.5, recordStepIndex: stepInBar)
            }

            // --- LEAD HAND (HATS / RIDE / LOW TOM OVERRIDE) WITH PHYSICAL 2-HAND & CRASH-RECOVERY RULES ---
            let skipHatForTwoHandBackbeat = isTwoHandedSixteenthHats && (snareLevel >= 2)
            let skipHatForCrashRecovery = !isElectronic && crashFiredOnBarDownbeat && (stepInBar == 1)
            let skipHatOnCrashDownbeat = !isElectronic && crashHit && (stepInBar == 0) && slot.leadHand == .auto

            if !skipHatForTwoHandBackbeat && !skipHatForCrashRecovery && !skipHatOnCrashDownbeat {
                let isPhraseOpenBark = phrasePickupStep14
                    && stepInBar == 14
                    && slot.leadHand == .auto
                    && !isElectronic
                    && (mutated.hatMode == .eighth || mutated.hatMode == .eighthAccent || mutated.hatMode == .sixteenth)

                let effectiveLead: LeadHandOverride = {
                    if slot.leadHand != .auto { return slot.leadHand }
                    if isPhraseOpenBark { return .hatOpen }
                    if crescendoHatLift && mutated.hatMode != .rideEighth && mutated.hatMode != .rideBellDrive && mutated.hatMode != .floorTomDrive && (stepInBar % 4 == 2) {
                        return .hatOpen
                    }
                    return .auto
                }()

                synthesizeLeadHandStep(
                    stepInBar: stepInBar,
                    hatMode: mutated.hatMode,
                    hatMask: mutated.hatAccentMask[mappedStep ?? fallbackPatStep],
                    leadHand: effectiveLead,
                    handRate: slot.handRate,
                    timeFeel: slot.timeFeel,
                    x: x,
                    y: y,
                    velScale: velScale,
                    isElectronic: isElectronic,
                    drummer: drummer,
                    rng: &cymbalRng,
                    emit: { part, stepPos, rawVel, dur in
                        appendHit(part: part, stepInBar: stepPos, rawVelocity: rawVel, durationBeats: dur, recordStepIndex: stepInBar)
                    }
                )
            }

            // --- BASE KIT TOMS (High Tom, Mid Tom, Low Tom) ---
            if let patStep = mappedStep {
                let thLvl = mutated.tomHighSteps[patStep]
                if thLvl > 0 && (x >= 0.22 || thLvl == 3) {
                    let v = (thLvl == 3 ? 110 : (thLvl == 2 ? 86 : 64))
                    appendHit(part: .tomHigh, stepInBar: Double(stepInBar), rawVelocity: Int(Double(v) * velScale), recordStepIndex: stepInBar)
                }
                let tmLvl = mutated.tomMidSteps[patStep]
                if tmLvl > 0 && (x >= 0.22 || tmLvl == 3) {
                    let v = (tmLvl == 3 ? 110 : (tmLvl == 2 ? 86 : 64))
                    appendHit(part: .tomMid, stepInBar: Double(stepInBar), rawVelocity: Int(Double(v) * velScale), recordStepIndex: stepInBar)
                }
                let tfLvl = mutated.tomFloorSteps[patStep]
                if tfLvl > 0 && slot.leadHand != .tomLow {
                    let v = (tfLvl == 3 ? 112 : (tfLvl == 2 ? 88 : 66))
                    appendHit(part: .tomLow, stepInBar: Double(stepInBar), rawVelocity: Int(Double(v) * velScale), recordStepIndex: stepInBar)
                }
            }

            // --- 5 FREE CUSTOM SLOTS (Manual Producer Modes + Smart Percussion Drummer Routing ONLY in Percussion Genre) ---
            for customPart in DrumPartID.customParts where kitTable.isAudible(customPart) {
                let cfg = kitTable.config(customPart)
                if cfg.customGroove != .off {
                    // Explicit user-chosen function for this custom slot (100% manual & predictable)
                    if let vel = customGrooveVelocity(
                        mode: cfg.customGroove,
                        stepInBar: stepInBar,
                        barIndex: barIndex,
                        kickLevel: kickLevel,
                        snareLevel: snareLevel,
                        fillStartStep: fillStartStep
                    ) {
                        let isBackboneLayer = (cfg.customGroove == .kickLayer || cfg.customGroove == .snareLayer)
                        let contour = isBackboneLayer ? 1.0 : handVelocityContour(stepInBar: stepInBar, isElectronic: isElectronic)
                        appendHit(part: customPart,
                                  stepInBar: Double(stepInBar),
                                  rawVelocity: Int(Double(vel) * contour * (isBackboneLayer ? backboneVelScale : velScale)),
                                  isPrimaryBackbone: isBackboneLayer,
                                  recordStepIndex: stepInBar)
                    }
                } else if pattern.genre == .percussion, let role = cfg.smartPercussionRole {
                    // Smart Percussion Drummer routing ONLY when genre == .percussion and slot is enabled with groove == .off
                    if let smartVel = smartPercussionVelocity(
                        role: role,
                        drummerIndex: drummer.indexInGenre,
                        stepInBar: stepInBar,
                        barIndex: barIndex,
                        x: x
                    ) {
                        let contour = handVelocityContour(stepInBar: stepInBar, isElectronic: false)
                        appendHit(part: customPart,
                                  stepInBar: Double(stepInBar),
                                  rawVelocity: Int(Double(smartVel) * contour * velScale),
                                  recordStepIndex: stepInBar)
                    }
                }
            }
        }

        // 2. Stylistic Fill or Silent Stop Generator for steps [fillStartStep..<16]
        if fillStartStep < 16 {
            generateFill(
                startStep: fillStartStep,
                fillStyle: pattern.fillStyle,
                fillOverride: effectiveFillType,
                complexity: fillComp,
                velScale: velScale,
                isElectronic: isElectronic,
                drummer: drummer,
                rng: &fillRng,
                emit: { part, stepPos, rawVel, flam in
                    let idx = min(15, max(0, Int(stepPos.rounded())))
                    appendHit(part: part,
                              stepInBar: stepPos,
                              rawVelocity: rawVel,
                              durationBeats: 0.12,
                              applySwing: true,
                              addFlamGrace: flam,
                              recordStepIndex: idx)
                }
            )
        }

        return out
    }

    // MARK: - Crash Placement Logic
    private static func shouldFireCrash(stepInBar: Int,
                                        barIndex: Int,
                                        patCrashLevel: Int,
                                        placement: CrashPlacementMode,
                                        y: Double,
                                        forceDownbeatCrash: Bool,
                                        suppressDownbeatCrash: Bool) -> Bool {
        if stepInBar == 0 && forceDownbeatCrash { return true }
        if stepInBar == 0 && suppressDownbeatCrash { return false }

        switch placement {
        case .off:
            return false
        case .bar1:
            return (stepInBar == 0 && barIndex == 0)
        case .every4:
            return (stepInBar == 0 && barIndex % 4 == 0)
        case .every2:
            return (stepInBar == 0 && barIndex % 2 == 0)
        case .auto:
            if stepInBar == 0 {
                return (barIndex == 0 && y > 0.52) || (patCrashLevel > 0 && (barIndex == 0 || y > 0.70))
            } else {
                return patCrashLevel > 0 && y > 0.62
            }
        }
    }

    // MARK: - Lead Hand Synthesis (with Lead Voice + Subdivision Overrides + R/L Hand Contour)
    private static func synthesizeLeadHandStep(stepInBar: Int,
                                               hatMode: HatMode,
                                               hatMask: Int,
                                               leadHand: LeadHandOverride,
                                               handRate: HandSubdivisionOverride,
                                               timeFeel: TimeFeelMode,
                                               x: Double,
                                               y: Double,
                                               velScale: Double,
                                               isElectronic: Bool,
                                               drummer: DrummerProfile,
                                               rng: inout SeededRNG,
                                               emit: (DrumPartID, Double, Int, Double) -> Void) {
        let contour = handVelocityContour(stepInBar: stepInBar, isElectronic: isElectronic)

        // Explicit Lead Hand or Subdivision Override path
        if leadHand != .auto || handRate != .auto {
            let targetPart: DrumPartID = {
                switch leadHand {
                case .hatClosed: return .hatClosed
                case .hatOpen: return .hatOpen
                case .ride: return .ride
                case .tomLow: return .tomLow
                case .auto:
                    if hatMode == .rideEighth || hatMode == .rideBellDrive || hatMode == .blastRide { return .ride }
                    if hatMode == .looseWash || hatMode == .offbeatOpen { return .hatOpen }
                    return .hatClosed
                }
            }()

            let effectiveRate: HandSubdivisionOverride = {
                if handRate != .auto { return handRate }
                switch hatMode {
                case .quarter, .pedalChug: return .quarter
                case .sixteenth, .sixteenthPush, .trapRolls: return .sixteenth
                default: return .eighth
                }
            }()

            let shouldStrike: Bool = {
                switch effectiveRate {
                case .quarter: return (stepInBar % 4 == 0)
                case .eighth, .auto: return (stepInBar % 2 == 0)
                case .sixteenth: return true
                }
            }()

            if shouldStrike {
                let baseVel: Double = (targetPart == .tomLow) ? 98.0 : (targetPart == .hatOpen ? 96.0 : 94.0)
                let dur: Double = (targetPart == .hatOpen) ? 0.34 : (targetPart == .ride ? 0.25 : 0.14)
                let finalPart: DrumPartID = (targetPart == .hatClosed && hatMask == 2 && stepInBar % 4 == 2) ? .hatOpen : targetPart
                emit(finalPart, Double(stepInBar), Int(baseVel * contour * velScale), finalPart == .hatOpen ? 0.32 : dur)
            }
            // Add subtle hi-hat pedal chick on beats 2 & 4 underneath Ride or Low Tom lead overrides
            if (targetPart == .ride || targetPart == .tomLow) && (stepInBar == 4 || stepInBar == 12) {
                emit(.hatPedal, Double(stepInBar), Int(66.0 * velScale), 0.12)
            }
            return
        }

        // Native pattern hat/ride logic (with R/L hand velocity contour)
        if hatMask == 3 && stepInBar != 0 { return }

        let useRide = (hatMode == .rideEighth || hatMode == .rideBellDrive || hatMode == .blastRide)
            || (y > 0.78 && drummer.traits.ridePreference > 0.55 && hatMode != .floorTomDrive && hatMode != .trapRolls)

        // In double-time feel, bump quarter/eighth patterns up slightly in energy naturally
        let forceEighth = (timeFeel == .doubleTime && hatMode == .quarter)

        switch hatMode {
        case .quarter:
            if stepInBar % 4 == 0 || (forceEighth && stepInBar % 2 == 0) {
                let p: DrumPartID = useRide ? .ride : (y > 0.72 ? .hatOpen : .hatClosed)
                emit(p, Double(stepInBar), Int(94.0 * contour * velScale), p == .hatOpen ? 0.32 : 0.22)
            } else if x > 0.70 && stepInBar % 2 == 0 {
                emit(.hatClosed, Double(stepInBar), Int(72.0 * contour * velScale), 0.14)
            }

        case .eighth:
            if stepInBar % 2 == 0 {
                let isDown = (stepInBar % 4 == 0)
                let p: DrumPartID
                if hatMask == 2 { p = .hatOpen }
                else if hatMask == 4 { p = .hatPedal }
                else if useRide { p = .ride }
                else { p = (isDown && y > 0.76 && drummer.traits.hatOpenness > 0.55) ? .hatOpen : .hatClosed }
                emit(p, Double(stepInBar), Int(92.0 * contour * velScale), p == .hatOpen ? 0.35 : 0.14)
            } else if x > 0.78 && (stepInBar == 7 || stepInBar == 15) {
                emit(.hatClosed, Double(stepInBar), Int(78.0 * contour * velScale), 0.10)
            }

        case .eighthAccent:
            if stepInBar % 2 == 0 {
                let isDown = (stepInBar % 4 == 0)
                let p: DrumPartID = (hatMask == 2) ? .hatOpen : (useRide ? .ride : ((isDown && y > 0.74) ? .hatOpen : .hatClosed))
                emit(p, Double(stepInBar), Int(98.0 * contour * velScale), p == .hatOpen ? 0.35 : 0.14)
            } else if x > 0.65 && (stepInBar % 4 == 3) {
                emit(.hatClosed, Double(stepInBar), Int(80.0 * contour * velScale), 0.10)
            }

        case .offbeatOpen:
            if stepInBar % 4 == 2 {
                emit(.hatOpen, Double(stepInBar), Int(98.0 * velScale), 0.34)
            } else if stepInBar % 4 == 0 && x > 0.32 {
                emit(.hatClosed, Double(stepInBar), Int(72.0 * contour * velScale), 0.12)
            } else if x > 0.62 && stepInBar % 2 == 1 {
                emit(.hatClosed, Double(stepInBar), Int(74.0 * contour * velScale), 0.10)
            }

        case .discoBark:
            if stepInBar % 4 == 2 {
                emit(.hatOpen, Double(stepInBar), Int(102.0 * velScale), 0.28)
            } else if stepInBar % 4 == 0 {
                emit(.hatPedal, Double(stepInBar), Int(76.0 * velScale), 0.12)
            } else if x > 0.45 && stepInBar % 4 == 3 {
                emit(.hatClosed, Double(stepInBar), Int(80.0 * contour * velScale), 0.10)
            }

        case .sixteenth:
            let densityOk = (stepInBar % 2 == 0) || (x >= 0.34)
            if densityOk {
                let isBeat = (stepInBar % 4 == 0)
                let p: DrumPartID = (hatMask == 2 && !isBeat) ? .hatOpen : .hatClosed
                emit(p, Double(stepInBar), Int(90.0 * contour * velScale), p == .hatOpen ? 0.28 : 0.10)
            }

        case .sixteenthPush:
            let densityOk = (stepInBar % 2 == 0) || (x >= 0.28)
            if densityOk {
                let isOffbeat = (stepInBar % 4 == 2)
                let isOpen = (isOffbeat && (stepInBar == 14 || hatMask == 2 || y > 0.72))
                let p: DrumPartID = isOpen ? .hatOpen : .hatClosed
                let base: Double = isOpen ? 104.0 : 88.0
                emit(p, Double(stepInBar), Int(base * contour * velScale), isOpen ? 0.30 : 0.10)
            }

        case .looseWash:
            if stepInBar % 2 == 0 {
                let isDown = (stepInBar % 4 == 0)
                let p: DrumPartID = useRide ? .ride : ((isDown || y > 0.62) ? .hatOpen : .hatClosed)
                emit(p, Double(stepInBar), Int(102.0 * contour * velScale), p == .hatOpen ? 0.32 : 0.20)
            }

        case .pedalChug:
            if stepInBar % 4 == 0 {
                emit(.hatPedal, Double(stepInBar), Int(88.0 * velScale), 0.14)
            } else if stepInBar % 4 == 2 && x > 0.38 {
                emit(.hatClosed, Double(stepInBar), Int(76.0 * contour * velScale), 0.14)
            }

        case .rideEighth:
            if stepInBar % 2 == 0 {
                emit(.ride, Double(stepInBar), Int(98.0 * contour * velScale), 0.25)
                if stepInBar == 4 || stepInBar == 12 {
                    emit(.hatPedal, Double(stepInBar), Int(64.0 * velScale), 0.10)
                }
            }

        case .rideBellDrive:
            if stepInBar % 2 == 0 {
                emit(.ride, Double(stepInBar), Int(110.0 * contour * velScale), 0.22)
            }

        case .blastRide:
            if stepInBar % 2 == 0 {
                emit(.ride, Double(stepInBar), Int(112.0 * contour * velScale), 0.18)
            }

        case .floorTomDrive:
            if (stepInBar == 4 || stepInBar == 12) && x > 0.25 {
                emit(.hatPedal, Double(stepInBar), Int(74.0 * velScale), 0.12)
            }

        case .trapRolls:
            if stepInBar % 2 == 0 {
                emit(.hatClosed, Double(stepInBar), Int(90.0 * contour * velScale), 0.10)
            }
            if x > 0.45 && (stepInBar == 6 || stepInBar == 14 || (x > 0.72 && stepInBar == 10)) {
                emit(.hatClosed, Double(stepInBar) + 0.5, Int(64.0 * velScale), 0.08)
                emit(.hatClosed, Double(stepInBar) + 1.0, Int(82.0 * velScale), 0.08)
                if rng.nextDouble() < x {
                    emit(.hatClosed, Double(stepInBar) + 1.5, Int(60.0 * velScale), 0.08)
                }
            } else if stepInBar == 12 && hatMask == 2 {
                emit(.hatOpen, Double(stepInBar), Int(92.0 * velScale), 0.25)
            }
        }
    }

    // MARK: - Style-Aware Fill & Silent Stop Generator (with R/L Alternating Contour + Snare Flams)
    private static func generateFill(startStep: Int,
                                     fillStyle: FillStyle,
                                     fillOverride: FillCharacterOverride,
                                     complexity: Double,
                                     velScale: Double,
                                     isElectronic: Bool,
                                     drummer: DrummerProfile,
                                     rng: inout SeededRNG,
                                     emit: (DrumPartID, Double, Int, Bool) -> Void) {
        let len = 16 - startStep
        guard len > 0 else { return }

        // Silent Stop / Dramatic Drop: cut drums completely dead for the fill zone!
        if fillOverride == .silentStop {
            // For 2-beat+ stops, leave a crisp muted accent on the beat before silence (optional) — or pure silence for 1-beat Beat-4 drop!
            return
        }

        // Helper for realistic alternating R/L hand dynamics inside fast snare & tom rolls
        func rlHandMult(index: Int) -> Double {
            if isElectronic { return (index % 2 == 0) ? 1.02 : 0.90 }
            return (index % 2 == 0) ? 1.04 : 0.78
        }

        // Explicit Fill Style Overrides
        switch fillOverride {
        case .snare:
            let strideVal = (complexity > 0.35) ? 1 : 2
            var hitIdx = 0
            for step in stride(from: startStep, to: 16, by: strideVal) {
                let progress = Double(step - startStep) / Double(len)
                let v = Int((72.0 + progress * 46.0) * rlHandMult(index: hitIdx) * velScale)
                let flam = (hitIdx == 0 || step == 14) && !isElectronic
                emit(.snare, Double(step), v, flam)
                if complexity > 0.72 && step == 15 {
                    emit(.snare, 15.5, Int(96.0 * velScale), false)
                }
                hitIdx += 1
            }
            if len >= 4 {
                emit(.kick, 15.0, Int(104.0 * velScale), false)
            }
            return

        case .tomCascade:
            if startStep == 0 { emit(.kick, 0.0, Int(112.0 * velScale), false) }
            let strideVal = (complexity > 0.35) ? 1 : 2
            var hitIdx = 0
            for step in stride(from: startStep, to: 16, by: strideVal) {
                let progress = Double(step - startStep) / Double(len)
                let part: DrumPartID
                if progress < 0.20 { part = .snare }
                else if progress < 0.48 { part = .tomHigh }
                else if progress < 0.76 { part = .tomMid }
                else { part = .tomLow }
                let v = Int((82.0 + progress * 38.0) * rlHandMult(index: hitIdx) * velScale)
                emit(part, Double(step), v, (hitIdx == 0 && part == .snare))
                hitIdx += 1
            }
            if complexity > 0.55 {
                emit(.kick, 15.0, Int(108.0 * velScale), false)
            }
            return

        case .linearKS:
            // Modern tight linear Kick-Snare-Tom-OpenHat pocket chops
            var hitIdx = 0
            for step in startStep..<16 {
                let progress = Double(step - startStep) / Double(len)
                let v = Int((82.0 + progress * 36.0) * rlHandMult(index: hitIdx) * velScale)
                let slotMod = (step - startStep) % 4
                if slotMod == 0 {
                    emit(.snare, Double(step), v, hitIdx == 0)
                } else if slotMod == 1 && complexity > 0.40 {
                    emit(.tomHigh, Double(step), Int(Double(v) * 0.9), false)
                } else if slotMod == 2 {
                    emit(.kick, Double(step), Int(112.0 * velScale), false)
                } else if slotMod == 3 && complexity > 0.30 {
                    emit(step == 15 ? .snare : .tomLow, Double(step), v, false)
                }
                hitIdx += 1
            }
            return

        case .buildRoll:
            // Rising 8th -> 16th -> 32nd Snare + Kick crescendo build
            let stepInc: Double = (complexity > 0.65) ? 0.5 : (complexity > 0.28 ? 1.0 : 2.0)
            var s = Double(startStep)
            var hitIdx = 0
            while s < 15.95 {
                let progress = (s - Double(startStep)) / Double(len)
                let v = Int((64.0 + progress * 58.0) * rlHandMult(index: hitIdx) * velScale)
                emit(.snare, s, v, false)
                if abs(s - s.rounded()) < 0.01 && Int(s.rounded()) % 4 == 0 {
                    emit(.kick, s, Int((96.0 + progress * 24.0) * velScale), false)
                }
                s += (progress > 0.72 && complexity > 0.50) ? 0.5 : stepInc
                hitIdx += 1
            }
            return

        case .auto, .silentStop:
            break
        }

        // AUTO genre/drummer native fills (upgraded with R/L hand contour + true snare flams)
        if startStep == 0 {
            emit(.kick, 0.0, Int(112.0 * velScale), false)
        }

        let useTomCascade = (rng.nextDouble() < (0.38 + drummer.traits.tomFillBias * 0.52))

        switch fillStyle {
        case .edmBuild:
            let stepInc: Double = (complexity > 0.68) ? 0.5 : (complexity > 0.32 ? 1.0 : 2.0)
            var s = Double(startStep)
            var hitIdx = 0
            while s < 15.95 {
                let progress = (s - Double(startStep)) / Double(len)
                let v = Int((66.0 + progress * 56.0) * rlHandMult(index: hitIdx) * velScale)
                emit(.snare, s, v, false)
                if Int(s) % 4 == 0 {
                    emit(.kick, s, Int(108.0 * velScale), false)
                }
                s += (progress > 0.70 && complexity > 0.55) ? 0.5 : stepInc
                hitIdx += 1
            }

        case .blackMetalBlast:
            var hitIdx = 0
            for step in startStep..<16 {
                let progress = Double(step - startStep) / Double(len)
                emit(.kick, Double(step), Int(114.0 * velScale), false)
                let part: DrumPartID
                if progress < 0.35 { part = .snare }
                else if progress < 0.58 { part = .tomHigh }
                else if progress < 0.80 { part = .tomMid }
                else { part = .tomLow }
                let v = Int((96.0 + progress * 24.0) * rlHandMult(index: hitIdx) * velScale)
                emit(part, Double(step), v, false)
                if complexity > 0.62 && step >= 12 {
                    emit(part, Double(step) + 0.5, Int(90.0 * velScale), false)
                }
                hitIdx += 1
            }

        case .heavyDoubleKick, .gothicCrescendo, .industrialStomp:
            let strideVal = (complexity > 0.40) ? 1 : 2
            var hitIdx = 0
            for step in stride(from: startStep, to: 16, by: strideVal) {
                let progress = Double(step - startStep) / Double(len)
                let v = Int((88.0 + progress * 32.0) * rlHandMult(index: hitIdx) * velScale)
                if complexity > 0.55 && (step % 4 == 2 || step % 4 == 3) && progress < 0.75 {
                    emit(.kick, Double(step), Int(114.0 * velScale), false)
                    if step % 2 == 0 { emit(.tomLow, Double(step), v, false) }
                } else {
                    let part: DrumPartID
                    if progress < 0.30 { part = .snare }
                    else if progress < 0.55 { part = .tomHigh }
                    else if progress < 0.78 { part = .tomMid }
                    else { part = .tomLow }
                    emit(part, Double(step), v, (hitIdx == 0 && part == .snare))
                }
                hitIdx += 1
            }
            if complexity > 0.72 {
                emit(.kick, 15.5, Int(112.0 * velScale), false)
            }

        case .synthTomRun:
            let strideVal = (complexity > 0.48) ? 1 : 2
            var hitIdx = 0
            for step in stride(from: startStep, to: 16, by: strideVal) {
                let progress = Double(step - startStep) / Double(len)
                let part: DrumPartID = progress < 0.34 ? .tomHigh : (progress < 0.67 ? .tomMid : .tomLow)
                emit(part, Double(step), Int((94.0 + progress * 24.0) * rlHandMult(index: hitIdx) * velScale), false)
                hitIdx += 1
            }
            emit(.snare, 14.0, Int(112.0 * velScale), false)

        case .percussionRoll:
            // Interlocking world percussion fill: doum-tek-ka darbuka / bodhrán / taiko crescendo across toms & snare
            let strideVal = (complexity > 0.34) ? 1 : 2
            var hitIdx = 0
            for step in stride(from: startStep, to: 16, by: strideVal) {
                let progress = Double(step - startStep) / Double(len)
                let v = Int((74.0 + progress * 44.0) * rlHandMult(index: hitIdx) * velScale)
                let cycle = hitIdx % 4
                let part: DrumPartID = (cycle == 0) ? .tomLow : ((cycle == 1) ? .tomHigh : ((cycle == 2) ? .tomMid : .snare))
                emit(part, Double(step), v, (step == 14 && part == .snare))
                if step == startStep || step == 15 {
                    emit(.kick, Double(step), Int((92.0 + progress * 24.0) * velScale), false)
                }
                hitIdx += 1
            }

        default:
            let strideVal = (complexity > 0.38) ? 1 : 2
            var hitIdx = 0
            for step in stride(from: startStep, to: 16, by: strideVal) {
                let progress = Double(step - startStep) / Double(len)
                let v = Int((76.0 + progress * 42.0) * rlHandMult(index: hitIdx) * velScale)

                if complexity > 0.58 && (step == startStep + 2 || step == 13) && rng.nextDouble() < 0.55 {
                    emit(.kick, Double(step), Int(108.0 * velScale), false)
                    hitIdx += 1
                    continue
                }

                if useTomCascade {
                    let part: DrumPartID
                    if progress < 0.28 { part = .snare }
                    else if progress < 0.52 { part = .tomHigh }
                    else if progress < 0.76 { part = .tomMid }
                    else { part = .tomLow }
                    emit(part, Double(step), v, (hitIdx == 0 && part == .snare))
                } else {
                    let part: DrumPartID = (step >= 14) ? .tomLow : ((step == 12) ? .tomHigh : .snare)
                    emit(part, Double(step), v, (hitIdx == 0 && part == .snare))
                }

                if complexity > 0.78 && step == 15 {
                    emit(.snare, 15.5, Int(96.0 * velScale), false)
                }
                hitIdx += 1
            }
            if len >= 4 && complexity > 0.30 {
                emit(.kick, 15.0, Int(104.0 * velScale), false)
            }
        }
    }

    // MARK: - Smart Percussion Drummer Routing (ONLY active in Percussion genre for enabled custom slots with groove == .off)
    private static func smartPercussionVelocity(role: SmartPercussionRole,
                                                drummerIndex: Int,
                                                stepInBar: Int,
                                                barIndex: Int,
                                                x: Double) -> Int? {
        switch role {
        case .lowDrum:
            // Middle Eastern Doum / Folk Bodhrán pulse / Asian Odaiko thunder
            switch drummerIndex {
            case 0: // Middle Eastern (Maqsum/Baladi doum on 0, 6, and beat-3 pickup)
                if stepInBar == 0 { return 112 }
                if stepInBar == 6 { return 96 }
                if stepInBar == 10 && x > 0.55 { return 84 }
                return nil
            case 1: // Folk (Bodhrán rolling 1 & 3 lilt)
                if stepInBar == 0 || stepInBar == 8 { return 108 }
                if (stepInBar == 6 || stepInBar == 14) && x > 0.42 { return 84 }
                return nil
            default: // Asian (Odaiko powerful downbeats + syncopated bar-2 lift)
                if stepInBar == 0 || stepInBar == 8 { return 116 }
                if barIndex % 2 == 1 && stepInBar == 10 { return 98 }
                return nil
            }

        case .handDrum:
            // Middle Eastern Darbuka tek-ka / Folk frame accents / Asian Shime-daiko interlock
            switch drummerIndex {
            case 0: // Darbuka Maqsum tek-ka pattern
                switch stepInBar {
                case 2, 10: return 96
                case 4, 12: return 108
                case 7, 14, 15: return x > 0.45 ? 74 : nil
                default: return nil
                }
            case 1: // Folk lively hand-drum / cajon groove
                switch stepInBar {
                case 4, 12: return 102
                case 3, 11: return x > 0.40 ? 78 : nil
                case 6, 14: return x > 0.55 ? 84 : nil
                default: return nil
                }
            default: // Asian Shime-daiko fast interlocking drive
                if stepInBar % 2 == 0 { return (stepInBar % 4 == 0) ? 104 : 82 }
                if x > 0.60 && (stepInBar == 7 || stepInBar == 15) { return 76 }
                return nil
            }

        case .shimmer:
            // Riq / Shaker / Tambourine continuous shimmer adapted to each world drummer
            if drummerIndex == 2 {
                // Asian: lighter offbeat shimmer so taiko dominates
                return (stepInBar % 4 == 2) ? 84 : nil
            }
            if stepInBar % 2 == 0 { return (stepInBar % 4 == 0) ? 90 : 72 }
            return (x > 0.48) ? 58 : nil

        case .woodClap:
            // Middle Eastern claps / Folk harvest claps / Asian Hyoshigi wood-clapper
            switch drummerIndex {
            case 0: return (stepInBar == 4 || stepInBar == 12 || (barIndex % 2 == 1 && stepInBar == 14)) ? 102 : nil
            case 1: return (stepInBar == 4 || stepInBar == 12) ? 104 : nil
            default: return (stepInBar == 0 || stepInBar == 6 || stepInBar == 12) ? 106 : nil
            }

        case .gongBell:
            // Ceremonial Gong / Bell accent on Bar 1 (and Bar 3 beat 1 at higher complexity)
            if stepInBar == 0 && (barIndex % 4 == 0 || (x > 0.65 && barIndex % 2 == 0)) {
                return 108
            }
            return nil
        }
    }

    // MARK: - Custom Percussion Slot Groove Generator (Manual Producer Functions)
    private static func customGrooveVelocity(mode: CustomPartGrooveMode,
                                             stepInBar: Int,
                                             barIndex: Int,
                                             kickLevel: Int,
                                             snareLevel: Int,
                                             fillStartStep: Int) -> Int? {
        switch mode {
        case .off:
            return nil
        case .quarter:
            return (stepInBar % 4 == 0) ? 96 : nil
        case .eighth:
            if stepInBar % 4 == 0 { return 96 }
            if stepInBar % 2 == 0 { return 74 }
            return nil
        case .sixteenth:
            if stepInBar % 4 == 0 { return 92 }
            if stepInBar % 2 == 0 { return 72 }
            return 54
        case .backbeat:
            return (stepInBar == 4 || stepInBar == 12) ? 108 : nil
        case .backbeatPush:
            if stepInBar == 4 || stepInBar == 12 { return 108 }
            if barIndex % 2 == 1 && stepInBar == 14 { return 94 }
            return nil
        case .offbeat:
            return (stepInBar % 4 == 2) ? 94 : nil
        case .syncopated:
            switch stepInBar {
            case 0: return 92
            case 3: return 74
            case 6: return 86
            case 10: return 82
            case 14: return 94
            default: return nil
            }
        case .latinClave:
            // Classic 3-2 clave / Afro-Cuban percussion pattern (steps 0, 3, 6, 10, 12)
            switch stepInBar {
            case 0: return 104
            case 3: return 88
            case 6: return 96
            case 10: return 92
            case 12: return 100
            default: return nil
            }
        case .kickLayer:
            guard kickLevel >= 2 else { return nil }
            return (kickLevel == 3) ? 116 : 114
        case .snareLayer:
            guard snareLevel >= 2 else { return nil }
            return (snareLevel == 3) ? 114 : 112
        case .downbeat:
            return (barIndex % 2 == 0 && stepInBar == 0) ? 108 : nil
        case .everyBar1:
            return (stepInBar == 0) ? 106 : nil
        case .fillAccent:
            let preFillStep = max(0, fillStartStep - 2)
            return (fillStartStep < 16 && stepInBar == preFillStep) ? 106 : nil
        }
    }
}
