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
}

public struct CompiledTimeline {
    public var events: [DrumXYMIDIEvent]
    public var totalBeats: Double
    public var loopEnabled: Bool
    public var previewGrid: SequencerStepGrid
}

public enum PatternGenerator {

    /// Compiles a Pattern Mode timeline (default 8 bars = 32 beats) + 2-bar Sequencer visualization grid.
    public static func compilePattern(slot: PatternSlotState,
                                      kitMap: KitMap,
                                      bars: Int = 8,
                                      tempo: Double = 120.0) -> CompiledTimeline {
        let clampedBars = max(1, min(32, bars))
        var events: [DrumXYMIDIEvent] = []
        events.reserveCapacity(clampedBars * 48)

        let pattern = PatternLibrary.shared.pattern(id: slot.patternId)
        let drummer = DrummerCatalog.drummer(id: slot.drummerId)
        let mutated = applyRegenerateVariant(pattern: pattern, slot: slot)

        var gridLanes: [DrumPartGroup: [Int]] = [:]
        for group in DrumPartGroup.allCases {
            gridLanes[group] = Array(repeating: 0, count: 32)
        }
        var hatOpenSteps = Set<Int>()

        for bar in 0..<clampedBars {
            let barOriginBeat = Double(bar) * 4.0
            let isBar4 = ((bar + 1) % 4 == 0)
            let isBar8 = ((bar + 1) % 8 == 0)
            let isFinalBar = (bar == clampedBars - 1)

            // Determine natural fill length in beats for this bar
            var fillBeats = 0.0
            let fillAmt = slot.macros.fillAmount
            if fillAmt > 0.04 {
                if isBar8 || isFinalBar {
                    if fillAmt > 0.78 { fillBeats = 4.0 }
                    else if fillAmt > 0.45 { fillBeats = 2.0 }
                    else if fillAmt > 0.16 { fillBeats = 1.0 }
                } else if isBar4 && fillAmt > 0.30 {
                    if fillAmt > 0.85 { fillBeats = 2.0 }
                    else { fillBeats = 1.0 }
                } else if (bar % 2 == 1) && fillAmt > 0.88 {
                    fillBeats = 1.0
                }
            }

            let barEvents = generateBar(
                barIndex: bar,
                globalBarIndex: bar,
                barOriginBeat: barOriginBeat,
                mutated: mutated,
                pattern: pattern,
                drummer: drummer,
                slot: slot,
                kitMap: kitMap,
                tempo: tempo,
                fillBeats: fillBeats,
                fillComplexityOverride: nil,
                intensityBoost: 0.0,
                forceDownbeatCrash: (bar == 0 && slot.macros.xyIntensity > 0.52),
                suppressDownbeatCrash: false,
                recordToGrid: (bar < 2),
                gridLanes: &gridLanes,
                hatOpenSteps: &hatOpenSteps
            )
            events.append(contentsOf: barEvents)
        }

        events.sort { $0.beatPosition < $1.beatPosition }
        return CompiledTimeline(
            events: events,
            totalBeats: Double(clampedBars) * 4.0,
            loopEnabled: true,
            previewGrid: SequencerStepGrid(lanes: gridLanes, hatOpenSteps: hatOpenSteps)
        )
    }

    /// Compiles a complete Song Mode timeline with smart section-to-section fill & chorus logic (Requirement 13).
    /// Smart transition logic ONLY runs here in Song Mode.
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

        var events: [DrumXYMIDIEvent] = []
        events.reserveCapacity(song.totalBars * 48)

        var dummyGrid: [DrumPartGroup: [Int]] = [:]
        var dummyOpen = Set<Int>()
        var globalBar = 0

        for blockIdx in 0..<song.blocks.count {
            let block = song.blocks[blockIdx]
            let safeSlotIdx = max(0, min(slots.count - 1, block.slotIndex))
            let slot = slots[safeSlotIdx]
            let pattern = PatternLibrary.shared.pattern(id: slot.patternId)
            let drummer = DrummerCatalog.drummer(id: slot.drummerId)
            let mutated = applyRegenerateVariant(pattern: pattern, slot: slot)

            let nextBlock: SongBlock? = {
                if blockIdx + 1 < song.blocks.count {
                    return song.blocks[blockIdx + 1]
                } else if song.loopSong && song.blocks.count > 1 {
                    return song.blocks[0]
                }
                return nil
            }()

            let prevBlock: SongBlock? = (blockIdx > 0) ? song.blocks[blockIdx - 1] : nil
            let currentEnergy = block.sectionRole.energyTier
            let nextEnergy = nextBlock?.sectionRole.energyTier ?? max(1, currentEnergy - 1)
            let prevEnergy = prevBlock?.sectionRole.energyTier ?? currentEnergy
            let energyDelta = nextEnergy - currentEnergy

            let leadingIntoChorus = song.smartTransitions && (
                nextBlock?.sectionRole == .chorus ||
                nextBlock?.sectionRole == .solo ||
                energyDelta >= 1
            )
            let droppingEnergy = song.smartTransitions && (energyDelta <= -1)
            let enteringBigSection = song.smartTransitions && (
                block.sectionRole == .chorus ||
                block.sectionRole == .solo ||
                (currentEnergy > prevEnergy)
            )
            let enteringQuietSection = song.smartTransitions && (
                block.sectionRole == .breakdown ||
                (block.sectionRole == .verse && prevBlock?.sectionRole == .chorus)
            )

            for localBar in 0..<block.bars {
                let barOriginBeat = Double(globalBar) * 4.0
                let isLastBarOfBlock = (localBar == block.bars - 1)
                let isFirstBarOfBlock = (localBar == 0)
                let isMidPhraseTurn = (!isLastBarOfBlock && (localBar + 1) % 4 == 0)

                var fillBeats = 0.0
                var fillComplexityOverride: Double? = nil
                var intensityBoost = 0.0

                if song.smartTransitions && isLastBarOfBlock {
                    if leadingIntoChorus {
                        // Smart Song Logic: build energy and inject a bigger fill leading into Chorus/Solo
                        let bigJump = (energyDelta >= 2) || (block.sectionRole == .preChorus && nextBlock?.sectionRole == .chorus)
                        fillBeats = bigJump ? 4.0 : 2.0
                        fillComplexityOverride = min(1.0, max(0.58, slot.macros.fillComplexity + (bigJump ? 0.30 : 0.20)))
                        intensityBoost = bigJump ? 0.16 : 0.10
                    } else if droppingEnergy {
                        // Tasteful controlled turnaround when stepping down from Chorus -> Verse/Breakdown
                        fillBeats = (slot.macros.fillAmount > 0.25) ? 1.5 : 1.0
                        fillComplexityOverride = max(0.25, slot.macros.fillComplexity * 0.78)
                        intensityBoost = -0.05
                    } else if block.sectionRole == .outro && nextBlock == nil {
                        // Resolving ending fill
                        fillBeats = 2.0
                        fillComplexityOverride = min(0.85, slot.macros.fillComplexity + 0.1)
                    } else if slot.macros.fillAmount > 0.12 {
                        fillBeats = (slot.macros.fillAmount > 0.65) ? 2.0 : 1.0
                    }
                } else if isMidPhraseTurn && slot.macros.fillAmount > 0.24 {
                    fillBeats = (slot.macros.fillAmount > 0.80) ? 2.0 : 1.0
                }

                let forceCrash = isFirstBarOfBlock && (
                    enteringBigSection ||
                    (globalBar == 0 && slot.macros.xyIntensity > 0.5)
                )
                let suppressCrash = isFirstBarOfBlock && enteringQuietSection

                let barEvents = generateBar(
                    barIndex: localBar,
                    globalBarIndex: globalBar,
                    barOriginBeat: barOriginBeat,
                    mutated: mutated,
                    pattern: pattern,
                    drummer: drummer,
                    slot: slot,
                    kitMap: kitMap,
                    tempo: tempo,
                    fillBeats: fillBeats,
                    fillComplexityOverride: fillComplexityOverride,
                    intensityBoost: intensityBoost,
                    forceDownbeatCrash: forceCrash,
                    suppressDownbeatCrash: suppressCrash,
                    recordToGrid: false,
                    gridLanes: &dummyGrid,
                    hatOpenSteps: &dummyOpen
                )
                events.append(contentsOf: barEvents)
                globalBar += 1
            }
        }

        events.sort { $0.beatPosition < $1.beatPosition }
        return CompiledTimeline(
            events: events,
            totalBeats: Double(max(1, globalBar)) * 4.0,
            loopEnabled: song.loopSong,
            previewGrid: .empty
        )
    }

    // MARK: - Regenerate Variant Mutator (Requirement 5)
    // Preserves core Kick & Snare spine; mutates primarily hats, toms, kick ghosts, and snare ghosts.
    private struct MutatedPattern {
        var kickSteps: [Int]
        var snareSteps: [Int]
        var tomHighSteps: [Int]
        var tomMidSteps: [Int]
        var tomFloorSteps: [Int]
        var crashSteps: [Int]
        var hatMode: HatMode
        var hatAccentMask: [Int]     // 32 steps: 0=normal, 1=accent, 2=open/bark, 3=skip, 4=pedal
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

        // 1. Hat articulation & rhythmic variant (primary change)
        let hatRoll = rng.nextDouble()
        if hatRoll < 0.25 && hatMode == .eighth { hatMode = .eighthAccent }
        else if hatRoll < 0.45 && hatMode == .eighthAccent { hatMode = .sixteenth }
        else if hatRoll < 0.60 && hatMode == .sixteenth { hatMode = .sixteenthPush }
        else if hatRoll < 0.72 && (hatMode == .eighth || hatMode == .eighthAccent) { hatMode = .offbeatOpen }

        for step in 0..<32 {
            let r = rng.nextDouble()
            if step % 4 == 2 && r < 0.24 {
                hatMask[step] = 2 // Open hat bark on offbeat
            } else if step % 2 == 1 && r < 0.18 {
                hatMask[step] = 1 // Subtle accent
            } else if step % 4 == 3 && r < 0.14 {
                hatMask[step] = 3 // Syncopated hat breath/skip
            } else if step % 4 == 2 && r > 0.90 {
                hatMask[step] = 4 // Pedal chick
            }
        }

        // 2. Snare ghost notes ONLY (never overwrite main backbeat level 3!)
        for step in 0..<32 {
            if s[step] == 1 {
                if rng.nextDouble() < 0.45 { s[step] = 0 }
            }
        }
        let ghostCandidates = [1, 3, 6, 7, 9, 11, 14, 15, 17, 19, 22, 23, 25, 27, 30, 31]
        let ghostTargetCount = 2 + rng.nextInt(5)
        for _ in 0..<ghostTargetCount {
            let step = ghostCandidates[rng.nextInt(ghostCandidates.count)]
            if s[step] == 0 && k[step] < 3 {
                s[step] = 1
            }
        }

        // 3. Kick ghost/pickup notes ONLY (never remove main kick level 3!)
        for step in 0..<32 {
            if k[step] == 1 {
                if rng.nextDouble() < 0.50 { k[step] = 0 }
            }
        }
        let kickGhostCandidates = [2, 3, 6, 7, 10, 11, 14, 15, 18, 19, 22, 23, 26, 27, 30, 31]
        let kickGhostCount = 1 + rng.nextInt(4)
        for _ in 0..<kickGhostCount {
            let step = kickGhostCandidates[rng.nextInt(kickGhostCandidates.count)]
            if k[step] == 0 && s[step] < 3 {
                k[step] = 1
            }
        }

        // 4. Subtle Tom accents & turnaround embellishments
        for step in 0..<32 {
            if th[step] == 1 { th[step] = 0 }
            if tm[step] == 1 { tm[step] = 0 }
        }
        let tomSpots = [14, 15, 28, 29, 30, 31]
        let tomCount = 1 + rng.nextInt(3)
        for _ in 0..<tomCount {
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
                                    mutated: MutatedPattern,
                                    pattern: DrumPatternDefinition,
                                    drummer: DrummerProfile,
                                    slot: PatternSlotState,
                                    kitMap: KitMap,
                                    tempo: Double,
                                    fillBeats: Double,
                                    fillComplexityOverride: Double?,
                                    intensityBoost: Double,
                                    forceDownbeatCrash: Bool,
                                    suppressDownbeatCrash: Bool,
                                    recordToGrid: Bool,
                                    gridLanes: inout [DrumPartGroup: [Int]],
                                    hatOpenSteps: inout Set<Int>) -> [DrumXYMIDIEvent] {
        var out: [DrumXYMIDIEvent] = []
        out.reserveCapacity(64)

        let m = slot.macros
        let x = max(0.0, min(1.0, m.xyComplexity))
        let y = max(0.0, min(1.0, m.xyIntensity + intensityBoost))
        let ghostAmt = m.ghostNotes
        let swingAmt = m.swing
        let humanizeAmt = m.humanize
        let fillComp = fillComplexityOverride ?? m.fillComplexity

        let barSeed: UInt64 = slot.variantSeed
            ^ UInt64(globalBarIndex &* 2654435761)
            ^ UInt64(pattern.indexInGroup &* 97531)
            ^ UInt64(drummer.indexInGenre &* 31337)
        var grooveRng = SeededRNG(seed: barSeed)
        var humanizeRng = SeededRNG(seed: barSeed ^ 0x517CC1B727220A95)
        var cymbalRng = SeededRNG(seed: barSeed ^ 0x94D049BB133111EB)
        var fillRng = SeededRNG(seed: barSeed ^ 0xBF58476D1CE4E5B9)

        let fillStartStep: Int = (fillBeats > 0.05) ? max(0, 16 - Int((fillBeats * 4.0).rounded())) : 16
        let halfIndex = barIndex % 2
        let channel = UInt8(kitMap.midiChannel & 0x0F)

        func isPartAudible(_ part: DrumPartID) -> Bool {
            if slot.mutedGroups.contains(part.group) { return false }
            let cfg = kitMap.config(for: part)
            return cfg.enabled && cfg.volume > 0.001
        }

        func appendHit(part: DrumPartID,
                       stepInBar: Double,
                       rawVelocity: Int,
                       durationBeats: Double = 0.14,
                       applySwing: Bool = true,
                       recordStepIndex: Int? = nil) {
            guard isPartAudible(part) else { return }
            let cfg = kitMap.config(for: part)

            // Swing calculation: shifts odd 16th steps (or odd 8ths for slower swing)
            var beatOffset = stepInBar * 0.25
            if applySwing && swingAmt > 0.001 {
                let stepInt = Int(stepInBar.rounded())
                if abs(stepInBar - Double(stepInt)) < 0.02 {
                    if stepInt % 2 == 1 {
                        // Max 16th swing = +1/12 beat (triplet feel)
                        beatOffset += swingAmt * (1.0 / 12.0) * 0.85
                    } else if (stepInt % 4 == 2) && (pattern.hatMode == .eighth || pattern.hatMode == .eighthAccent || pattern.hatMode == .looseWash || pattern.hatMode == .rideEighth) && swingAmt > 0.20 {
                        // Subtle 8th-note shuffle feel for swung rock/grunge/blues patterns
                        beatOffset += (swingAmt - 0.20) * (1.0 / 8.0) * 0.65
                    }
                }
            }

            // Humanize timing & velocity
            var vel = Double(rawVelocity)
            if humanizeAmt > 0.001 {
                let electronicScale = pattern.genre.isElectronicLeaning ? 0.30 : 1.0
                let msJitter = (drummer.traits.timingBiasMs * 0.6 + humanizeRng.nextSigned() * 11.0 * electronicScale) * humanizeAmt
                let beatsPerMs = (tempo / 60.0) / 1000.0
                beatOffset += msJitter * beatsPerMs
                vel += humanizeRng.nextSigned() * 11.0 * humanizeAmt * electronicScale
            }

            // Keep beat within valid non-negative bar range
            let finalBeat = max(0.0, barOriginBeat + beatOffset)
            let clampedRawVel = max(1, min(127, Int(vel.rounded())))
            let mappedVel = cfg.mappedVelocity(from: clampedRawVel)

            out.append(DrumXYMIDIEvent(
                beatPosition: finalBeat,
                durationBeats: durationBeats,
                note: UInt8(cfg.midiNote & 0x7F),
                velocity: mappedVel,
                channel: channel,
                partIndex: part.partIndex
            ))

            if recordToGrid, let sIdx = recordStepIndex {
                let gridStep = halfIndex * 16 + sIdx
                if gridStep >= 0 && gridStep < 32 {
                    var lane = gridLanes[part.group] ?? Array(repeating: 0, count: 32)
                    lane[gridStep] = max(lane[gridStep], Int(mappedVel))
                    gridLanes[part.group] = lane
                    if part == .hatOpen || part == .hatHalfOpen {
                        hatOpenSteps.insert(gridStep)
                    }
                }
            }
        }

        // Dynamic velocity curve from Y-axis intensity (Soft <-> Loud)
        let velScale = 0.58 + y * 0.52 // 0.58x at Y=0 -> 1.10x at Y=1

        // 1. Main groove steps (up to fillStartStep)
        for stepInBar in 0..<fillStartStep {
            let patStep = halfIndex * 16 + stepInBar

            // --- KICK ---
            let kickLevel: Int
            if slot.customKS.kickEnabled {
                kickLevel = slot.customKS.kickSteps[patStep]
            } else {
                var lvl = mutated.kickSteps[patStep]
                // XY Complexity scaling for Kick
                if x < 0.28 && lvl == 1 { lvl = 0 }
                if x < 0.16 && lvl == 2 && stepInBar != 0 { lvl = 0 }
                if x > 0.72 && lvl == 0 && (stepInBar == 10 || stepInBar == 14) && grooveRng.nextDouble() < (x - 0.65) * 0.9 * (0.4 + drummer.traits.doubleKickAffinity) {
                    lvl = 2
                }
                if x > 0.84 && lvl == 0 && (stepInBar == 3 || stepInBar == 11) && grooveRng.nextDouble() < drummer.traits.doubleKickAffinity * 0.6 {
                    lvl = 1
                }
                kickLevel = lvl
            }

            if kickLevel > 0 {
                let baseVel: Int = (kickLevel == 3) ? 116 : (kickLevel == 2 ? 92 : 62)
                appendHit(part: .kick, stepInBar: Double(stepInBar), rawVelocity: Int(Double(baseVel) * velScale), recordStepIndex: stepInBar)
            }

            // --- SNARE ---
            let snareLevel: Int
            if slot.customKS.snareEnabled {
                snareLevel = slot.customKS.snareSteps[patStep]
            } else {
                var lvl = mutated.snareSteps[patStep]
                if lvl == 1 {
                    // Ghost note gate controlled by Ghost Notes macro + drummer affinity
                    if ghostAmt < 0.08 {
                        lvl = 0
                    } else if grooveRng.nextDouble() > (ghostAmt * 0.85 + drummer.traits.ghostAffinity * 0.35) {
                        lvl = 0
                    }
                } else if lvl == 0 && ghostAmt > 0.30 {
                    // Inject extra musical snare ghost notes on natural off-16th pockets
                    let isGhostPocket = (stepInBar == 3 || stepInBar == 7 || stepInBar == 9 || stepInBar == 11 || stepInBar == 15)
                    if isGhostPocket && kickLevel < 3 {
                        let prob = (ghostAmt - 0.25) * (0.28 + drummer.traits.ghostAffinity * 0.38) * (0.6 + x * 0.6)
                        if grooveRng.nextDouble() < prob {
                            lvl = 1
                        }
                    }
                }
                snareLevel = lvl
            }

            if snareLevel > 0 {
                let baseVel: Int
                if snareLevel == 3 { baseVel = 114 }
                else if snareLevel == 2 { baseVel = 88 }
                else { baseVel = Int(30.0 + ghostAmt * 32.0) }
                appendHit(part: .snare, stepInBar: Double(stepInBar), rawVelocity: Int(Double(baseVel) * velScale), recordStepIndex: stepInBar)
            }

            // --- HATS / RIDE ---
            synthesizeCymbalStep(
                stepInBar: stepInBar,
                patStep: patStep,
                hatMode: mutated.hatMode,
                hatMask: mutated.hatAccentMask[patStep],
                x: x,
                y: y,
                velScale: velScale,
                drummer: drummer,
                rng: &cymbalRng,
                emit: { part, stepPos, rawVel, dur in
                    appendHit(part: part, stepInBar: stepPos, rawVelocity: rawVel, durationBeats: dur, recordStepIndex: stepInBar)
                }
            )

            // --- TOMS ---
            let thLvl = mutated.tomHighSteps[patStep]
            let tmLvl = mutated.tomMidSteps[patStep]
            let tfLvl = mutated.tomFloorSteps[patStep]
            if thLvl > 0 && (x >= 0.22 || thLvl == 3) {
                let v = (thLvl == 3 ? 110 : (thLvl == 2 ? 86 : 64))
                appendHit(part: .tomHigh, stepInBar: Double(stepInBar), rawVelocity: Int(Double(v) * velScale), recordStepIndex: stepInBar)
            }
            if tmLvl > 0 && (x >= 0.22 || tmLvl == 3) {
                let v = (tmLvl == 3 ? 110 : (tmLvl == 2 ? 86 : 64))
                appendHit(part: .tomMid, stepInBar: Double(stepInBar), rawVelocity: Int(Double(v) * velScale), recordStepIndex: stepInBar)
            }
            if tfLvl > 0 {
                let v = (tfLvl == 3 ? 112 : (tfLvl == 2 ? 88 : 66))
                appendHit(part: .tomFloor, stepInBar: Double(stepInBar), rawVelocity: Int(Double(v) * velScale), recordStepIndex: stepInBar)
            }

            // --- CRASH ---
            if stepInBar == 0 {
                let wantsCrash = forceDownbeatCrash || (!suppressDownbeatCrash && mutated.crashSteps[patStep] > 0 && (barIndex == 0 || y > 0.70))
                if wantsCrash {
                    let crashVel = Int(Double(forceDownbeatCrash ? 114 : 102) * velScale)
                    appendHit(part: .crash, stepInBar: 0.0, rawVelocity: crashVel, durationBeats: 0.5, recordStepIndex: 0)
                }
            } else if !suppressDownbeatCrash && mutated.crashSteps[patStep] > 0 && y > 0.62 {
                appendHit(part: .crash, stepInBar: Double(stepInBar), rawVelocity: Int(96.0 * velScale), durationBeats: 0.4, recordStepIndex: stepInBar)
            }

            // --- 5 CUSTOM BLANK SLOTS (Tambourine, Conga, Cowbell, Clap, etc.) ---
            for customPart in [DrumPartID.custom1, .custom2, .custom3, .custom4, .custom5] {
                let cfg = kitMap.config(for: customPart)
                guard cfg.enabled && cfg.customGroove != .off && !slot.mutedGroups.contains(customPart.group) else { continue }
                if let vel = customGrooveVelocity(mode: cfg.customGroove, stepInBar: stepInBar, barIndex: barIndex) {
                    appendHit(part: customPart, stepInBar: Double(stepInBar), rawVelocity: Int(Double(vel) * velScale), recordStepIndex: stepInBar)
                }
            }
        }

        // 2. Stylistic Fill Generator for steps [fillStartStep..<16]
        if fillStartStep < 16 {
            generateFill(
                startStep: fillStartStep,
                fillStyle: pattern.fillStyle,
                complexity: fillComp,
                velScale: velScale,
                drummer: drummer,
                rng: &fillRng,
                emit: { part, stepPos, rawVel in
                    let idx = min(15, max(0, Int(stepPos.rounded())))
                    appendHit(part: part, stepInBar: stepPos, rawVelocity: rawVel, durationBeats: 0.12, applySwing: true, recordStepIndex: idx)
                }
            )
        }

        return out
    }

    // MARK: - Hat / Ride Articulation Synthesis
    private static func synthesizeCymbalStep(stepInBar: Int,
                                             patStep: Int,
                                             hatMode: HatMode,
                                             hatMask: Int,
                                             x: Double,
                                             y: Double,
                                             velScale: Double,
                                             drummer: DrummerProfile,
                                             rng: inout SeededRNG,
                                             emit: (DrumPartID, Double, Int, Double) -> Void) {
        if hatMask == 3 && stepInBar != 0 { return } // Regenerate syncopated breath

        // High Y intensity can organically lift closed hats to half-open or ride depending on drummer preference
        let useRide = (hatMode == .rideEighth || hatMode == .rideBellDrive || hatMode == .blastRide)
            || (y > 0.78 && drummer.traits.ridePreference > 0.55 && hatMode != .floorTomDrive && hatMode != .trapRolls)

        let closedPart: DrumPartID = (y < 0.42) ? .hatTight : .hatClosed
        let loosePart: DrumPartID = (y > 0.72 || drummer.traits.hatOpenness > 0.65) ? .hatHalfOpen : .hatClosed

        switch hatMode {
        case .quarter:
            if stepInBar % 4 == 0 {
                let p: DrumPartID = useRide ? .ride : loosePart
                emit(p, Double(stepInBar), Int(94.0 * velScale), 0.22)
            } else if x > 0.70 && stepInBar % 2 == 0 {
                emit(closedPart, Double(stepInBar), Int(66.0 * velScale), 0.14)
            }

        case .eighth:
            if stepInBar % 2 == 0 {
                let isDown = (stepInBar % 4 == 0)
                let p: DrumPartID
                if hatMask == 2 { p = .hatOpen }
                else if hatMask == 4 { p = .hatPedal }
                else if useRide { p = (isDown && y > 0.80) ? .rideBell : .ride }
                else { p = (isDown && y > 0.66) ? loosePart : closedPart }
                let v = isDown ? 92 : 70
                emit(p, Double(stepInBar), Int(Double(v) * velScale), p == .hatOpen ? 0.35 : 0.14)
            } else if x > 0.78 && (stepInBar == 7 || stepInBar == 15) {
                emit(closedPart, Double(stepInBar), Int(56.0 * velScale), 0.10)
            }

        case .eighthAccent:
            if stepInBar % 2 == 0 {
                let isDown = (stepInBar % 4 == 0)
                let p: DrumPartID = (hatMask == 2) ? .hatOpen : (useRide ? .ride : (isDown ? loosePart : closedPart))
                let v = isDown ? 102 : 76
                emit(p, Double(stepInBar), Int(Double(v) * velScale), p == .hatOpen ? 0.35 : 0.14)
            } else if x > 0.65 && (stepInBar % 4 == 3) {
                emit(.hatTight, Double(stepInBar), Int(60.0 * velScale), 0.10)
            }

        case .offbeatOpen:
            if stepInBar % 4 == 2 {
                emit(.hatOpen, Double(stepInBar), Int(98.0 * velScale), 0.32)
            } else if stepInBar % 4 == 0 && x > 0.32 {
                emit(closedPart, Double(stepInBar), Int(72.0 * velScale), 0.12)
            } else if x > 0.62 && stepInBar % 2 == 1 {
                emit(.hatTight, Double(stepInBar), Int(54.0 * velScale), 0.10)
            }

        case .discoBark:
            if stepInBar % 4 == 2 {
                emit(.hatOpen, Double(stepInBar), Int(102.0 * velScale), 0.28)
            } else if stepInBar % 4 == 0 {
                emit(.hatPedal, Double(stepInBar), Int(74.0 * velScale), 0.12)
            } else if x > 0.45 && stepInBar % 4 == 3 {
                emit(.hatTight, Double(stepInBar), Int(62.0 * velScale), 0.10)
            }

        case .sixteenth:
            let densityOk = (stepInBar % 2 == 0) || (x >= 0.34)
            if densityOk {
                let isBeat = (stepInBar % 4 == 0)
                let isEighth = (stepInBar % 2 == 0)
                let p: DrumPartID = (hatMask == 2 && !isBeat) ? .hatOpen : (isBeat ? closedPart : .hatTight)
                let v = isBeat ? 92 : (isEighth ? 74 : 56)
                emit(p, Double(stepInBar), Int(Double(v) * velScale), p == .hatOpen ? 0.28 : 0.10)
            }

        case .sixteenthPush:
            let densityOk = (stepInBar % 2 == 0) || (x >= 0.28)
            if densityOk {
                let isOffbeat = (stepInBar % 4 == 2)
                let isOpen = (isOffbeat && (stepInBar == 14 || hatMask == 2 || y > 0.72))
                let p: DrumPartID = isOpen ? .hatOpen : (stepInBar % 4 == 0 ? closedPart : .hatTight)
                let v = isOpen ? 98 : (stepInBar % 4 == 0 ? 88 : (stepInBar % 2 == 0 ? 78 : 58))
                emit(p, Double(stepInBar), Int(Double(v) * velScale), isOpen ? 0.30 : 0.10)
            }

        case .looseWash:
            if stepInBar % 2 == 0 {
                let isDown = (stepInBar % 4 == 0)
                let p: DrumPartID = useRide ? (isDown ? .rideBell : .ride) : ((isDown || y > 0.68) ? .hatHalfOpen : .hatOpen)
                let v = isDown ? 104 : 84
                emit(p, Double(stepInBar), Int(Double(v) * velScale), 0.28)
            }

        case .pedalChug:
            if stepInBar % 4 == 0 {
                emit(.hatPedal, Double(stepInBar), Int(86.0 * velScale), 0.14)
            } else if stepInBar % 4 == 2 && x > 0.38 {
                emit(closedPart, Double(stepInBar), Int(72.0 * velScale), 0.14)
            }

        case .rideEighth:
            if stepInBar % 2 == 0 {
                let isDown = (stepInBar % 4 == 0)
                let p: DrumPartID = (isDown && (y > 0.74 || hatMask == 1)) ? .rideBell : .ride
                let v = isDown ? 98 : 76
                emit(p, Double(stepInBar), Int(Double(v) * velScale), 0.25)
                if stepInBar == 4 || stepInBar == 12 {
                    // Subtle chick on beats 2 & 4
                    emit(.hatPedal, Double(stepInBar), Int(64.0 * velScale), 0.10)
                }
            }

        case .rideBellDrive:
            if stepInBar % 2 == 0 {
                let isDown = (stepInBar % 4 == 0)
                let p: DrumPartID = (isDown || y > 0.64) ? .rideBell : .ride
                let v = isDown ? 108 : 88
                emit(p, Double(stepInBar), Int(Double(v) * velScale), 0.22)
            }

        case .blastRide:
            if stepInBar % 2 == 0 {
                let p: DrumPartID = (stepInBar % 4 == 0) ? .rideBell : .ride
                emit(p, Double(stepInBar), Int(108.0 * velScale), 0.18)
            }

        case .floorTomDrive:
            // Keep minimal hat pedal pulse under floor-tom grooves
            if (stepInBar == 4 || stepInBar == 12) && x > 0.30 {
                emit(.hatPedal, Double(stepInBar), Int(72.0 * velScale), 0.12)
            }

        case .trapRolls:
            if stepInBar % 2 == 0 {
                emit(.hatTight, Double(stepInBar), Int(88.0 * velScale), 0.10)
            }
            // Fast 32nd-note trap hat roll bursts on high complexity
            if x > 0.45 && (stepInBar == 6 || stepInBar == 14 || (x > 0.72 && stepInBar == 10)) {
                emit(.hatTight, Double(stepInBar) + 0.5, Int(72.0 * velScale), 0.08)
                emit(.hatTight, Double(stepInBar) + 1.0, Int(80.0 * velScale), 0.08)
                if rng.nextDouble() < x {
                    emit(.hatTight, Double(stepInBar) + 1.5, Int(66.0 * velScale), 0.08)
                }
            } else if stepInBar == 12 && hatMask == 2 {
                emit(.hatOpen, Double(stepInBar), Int(90.0 * velScale), 0.25)
            }
        }
    }

    // MARK: - Style-Aware Fill Generator
    private static func generateFill(startStep: Int,
                                     fillStyle: FillStyle,
                                     complexity: Double,
                                     velScale: Double,
                                     drummer: DrummerProfile,
                                     rng: inout SeededRNG,
                                     emit: (DrumPartID, Double, Int) -> Void) {
        let len = 16 - startStep
        guard len > 0 else { return }

        // Keep kick pulse anchored on beat 1/3 if long fill
        if startStep == 0 {
            emit(.kick, 0.0, Int(112.0 * velScale))
        }

        let useTomCascade = (rng.nextDouble() < (0.35 + drummer.traits.tomFillBias * 0.55))

        switch fillStyle {
        case .edmBuild:
            // Classic EDM rising snare roll: 8ths -> 16ths -> 32nds with crescendo
            let stepInc: Double = (complexity > 0.68) ? 0.5 : (complexity > 0.32 ? 1.0 : 2.0)
            var s = Double(startStep)
            while s < 15.95 {
                let progress = (s - Double(startStep)) / Double(len)
                let v = Int((66.0 + progress * 56.0) * velScale)
                emit(.snare, s, v)
                if Int(s) % 4 == 0 {
                    emit(.kick, s, Int(108.0 * velScale))
                }
                s += (progress > 0.70 && complexity > 0.55) ? 0.5 : stepInc
            }

        case .blackMetalBlast:
            // Blistering snare + double-kick + rapid descending tom burst
            for step in startStep..<16 {
                let progress = Double(step - startStep) / Double(len)
                emit(.kick, Double(step), Int(114.0 * velScale))
                let part: DrumPartID
                if progress < 0.35 { part = .snare }
                else if progress < 0.60 { part = .tomHigh }
                else if progress < 0.80 { part = .tomMid }
                else { part = .tomFloor }
                emit(part, Double(step), Int((96.0 + progress * 24.0) * velScale))
                if complexity > 0.62 && step >= 12 {
                    emit(part, Double(step) + 0.5, Int(98.0 * velScale))
                }
            }

        case .heavyDoubleKick, .gothicCrescendo, .industrialStomp:
            // Heavy snare-tom accents punctuated by double kicks
            let strideVal = (complexity > 0.40) ? 1 : 2
            for step in stride(from: startStep, to: 16, by: strideVal) {
                let progress = Double(step - startStep) / Double(len)
                let v = Int((88.0 + progress * 32.0) * velScale)
                if complexity > 0.55 && (step % 4 == 2 || step % 4 == 3) && progress < 0.75 {
                    emit(.kick, Double(step), Int(114.0 * velScale))
                    if step % 2 == 0 { emit(.tomFloor, Double(step), v) }
                } else {
                    let part: DrumPartID
                    if progress < 0.30 { part = .snare }
                    else if progress < 0.55 { part = .tomHigh }
                    else if progress < 0.78 { part = .tomMid }
                    else { part = .tomFloor }
                    emit(part, Double(step), v)
                }
            }
            if complexity > 0.72 {
                emit(.kick, 15.5, Int(112.0 * velScale))
            }

        case .synthTomRun:
            // Iconic 80s Simmons descending tom run
            let strideVal = (complexity > 0.48) ? 1 : 2
            for step in stride(from: startStep, to: 16, by: strideVal) {
                let progress = Double(step - startStep) / Double(len)
                let part: DrumPartID = progress < 0.34 ? .tomHigh : (progress < 0.67 ? .tomMid : .tomFloor)
                emit(part, Double(step), Int((94.0 + progress * 24.0) * velScale))
            }
            emit(.snare, 14.0, Int(112.0 * velScale))

        default:
            // Classic Rock / Pop / Indie / Post-Punk / Grunge organic fills
            let strideVal = (complexity > 0.38) ? 1 : 2
            for step in stride(from: startStep, to: 16, by: strideVal) {
                let progress = Double(step - startStep) / Double(len)
                let v = Int((78.0 + progress * 38.0) * velScale)

                // Linear kick gaps on complex fills
                if complexity > 0.60 && (step == startStep + 2 || step == 13) && rng.nextDouble() < 0.55 {
                    emit(.kick, Double(step), Int(108.0 * velScale))
                    continue
                }

                if useTomCascade {
                    let part: DrumPartID
                    if progress < 0.28 { part = .snare }
                    else if progress < 0.52 { part = .tomHigh }
                    else if progress < 0.76 { part = .tomMid }
                    else { part = .tomFloor }
                    emit(part, Double(step), v)
                } else {
                    // Snare-led linear turnaround with floor tom punch on final beat
                    let part: DrumPartID = (step >= 14) ? .tomFloor : ((step == 12) ? .tomHigh : .snare)
                    emit(part, Double(step), v)
                }

                // Subtle 32nd-note flam/drag near climax of complex fills
                if complexity > 0.78 && step == 15 {
                    emit(.snare, 15.5, Int(102.0 * velScale))
                }
            }
            // Open hat or kick pickup on final 8th for natural forward pull
            if len >= 4 && complexity > 0.30 {
                emit(.kick, 15.0, Int(104.0 * velScale))
            }
        }
    }

    // MARK: - Custom Percussion Slot Groove Generator
    private static func customGrooveVelocity(mode: CustomPartGrooveMode, stepInBar: Int, barIndex: Int) -> Int? {
        switch mode {
        case .off:
            return nil
        case .quarter:
            return (stepInBar % 4 == 0) ? 94 : nil
        case .eighth:
            if stepInBar % 4 == 0 { return 96 }
            if stepInBar % 2 == 0 { return 72 }
            return nil
        case .sixteenth:
            if stepInBar % 4 == 0 { return 90 }
            if stepInBar % 2 == 0 { return 70 }
            return 52
        case .backbeat:
            return (stepInBar == 4 || stepInBar == 12) ? 108 : nil
        case .offbeat:
            return (stepInBar % 4 == 2) ? 92 : nil
        case .syncopated:
            // Classic conga / percussion groove
            switch stepInBar {
            case 0: return 92
            case 3: return 74
            case 6: return 86
            case 10: return 82
            case 14: return 94
            default: return nil
            }
        case .downbeat:
            return (barIndex % 2 == 0 && stepInBar == 0) ? 106 : nil
        }
    }
}
