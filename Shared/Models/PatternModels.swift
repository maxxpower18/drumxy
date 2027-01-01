import Foundation

/// Pattern macro parameters + XY pad coordinates (Requirements 2, 3, 11).
public struct MacroSettings: Codable, Equatable {
    public var xyComplexity: Double   // X-axis: 0.0 (Simple) ... 1.0 (Complex)
    public var xyIntensity: Double    // Y-axis: 0.0 (Soft) ... 1.0 (Loud)
    public var humanize: Double       // 0.0 ... 1.0
    public var swing: Double          // 0.0 ... 1.0 (0 = 50% straight, 1 = 67% triplet swing)
    public var fillAmount: Double     // 0.0 ... 1.0
    public var fillComplexity: Double // 0.0 ... 1.0
    public var ghostNotes: Double     // 0.0 ... 1.0

    public init(xyComplexity: Double = 0.5,
                xyIntensity: Double = 0.6,
                humanize: Double = 0.3,
                swing: Double = 0.0,
                fillAmount: Double = 0.35,
                fillComplexity: Double = 0.45,
                ghostNotes: Double = 0.3) {
        self.xyComplexity = xyComplexity
        self.xyIntensity = xyIntensity
        self.humanize = humanize
        self.swing = swing
        self.fillAmount = fillAmount
        self.fillComplexity = fillComplexity
        self.ghostNotes = ghostNotes
    }
}

/// Custom user-drawn Kick & Snare step override (Requirement 4: draw Kick and Snare ONLY).
/// Supports up to 8 full bars (128 16th-note steps): 0 = Off, 1 = Ghost, 2 = Normal, 3 = Loud/Accent.
public struct CustomKickSnareOverride: Codable, Equatable {
    public static let maxSteps = 128

    public var kickEnabled: Bool
    public var snareEnabled: Bool
    public var kickSteps: [Int]   // count == 128 (8 bars x 16 steps)
    public var snareSteps: [Int]  // count == 128 (8 bars x 16 steps)

    public init(kickEnabled: Bool = false,
                snareEnabled: Bool = false,
                kickSteps: [Int] = Array(repeating: 0, count: 128),
                snareSteps: [Int] = Array(repeating: 0, count: 128)) {
        self.kickEnabled = kickEnabled
        self.snareEnabled = snareEnabled
        self.kickSteps = Self.normalizedSteps(kickSteps)
        self.snareSteps = Self.normalizedSteps(snareSteps)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.kickEnabled = try c.decodeIfPresent(Bool.self, forKey: .kickEnabled) ?? false
        self.snareEnabled = try c.decodeIfPresent(Bool.self, forKey: .snareEnabled) ?? false
        let rawK = try c.decodeIfPresent([Int].self, forKey: .kickSteps) ?? []
        let rawS = try c.decodeIfPresent([Int].self, forKey: .snareSteps) ?? []
        self.kickSteps = Self.normalizedSteps(rawK)
        self.snareSteps = Self.normalizedSteps(rawS)
    }

    public static func normalizedSteps(_ src: [Int]) -> [Int] {
        if src.count == maxSteps { return src }
        guard !src.isEmpty else { return Array(repeating: 0, count: maxSteps) }
        return (0..<maxSteps).map { src[$0 % src.count] }
    }

    public mutating func clearAll() {
        kickEnabled = false
        snareEnabled = false
        kickSteps = Array(repeating: 0, count: Self.maxSteps)
        snareSteps = Array(repeating: 0, count: Self.maxSteps)
    }
}

/// Section energy role used by Song Mode's smart transition & chorus-fill engine (Requirement 13).
public enum SongSectionRole: String, CaseIterable, Codable, Identifiable {
    case intro = "Intro"
    case verse = "Verse"
    case preChorus = "Pre-Chorus"
    case chorus = "Chorus"
    case bridge = "Bridge"
    case breakdown = "Breakdown"
    case solo = "Solo"
    case outro = "Outro"

    public var id: String { rawValue }

    /// Relative energy tier 1..5 used to decide fill scale & crash pickups in Song Mode.
    public var energyTier: Int {
        switch self {
        case .breakdown: return 1
        case .intro, .outro: return 2
        case .verse: return 3
        case .preChorus, .bridge: return 4
        case .chorus, .solo: return 5
        }
    }

    public static func inferred(from slotName: String) -> SongSectionRole {
        let lower = slotName.lowercased()
        if lower.contains("pre") { return .preChorus }
        if lower.contains("chorus") || lower.contains("hook") || lower.contains("drop") { return .chorus }
        if lower.contains("intro") { return .intro }
        if lower.contains("outro") || lower.contains("end") { return .outro }
        if lower.contains("bridge") { return .bridge }
        if lower.contains("break") || lower.contains("quiet") { return .breakdown }
        if lower.contains("solo") || lower.contains("lead") { return .solo }
        return .verse
    }
}

/// Overrides the drummer's lead hand voice (Logic Session Drummer style).
public enum LeadHandOverride: String, CaseIterable, Codable, Identifiable {
    case auto = "Auto"
    case hatClosed = "Clsd HH"
    case hatOpen = "Open HH"
    case ride = "Ride"
    case tomLow = "Low Tom"

    public var id: String { rawValue }
}

/// Overrides the drummer's lead hand rhythmic subdivision.
public enum HandSubdivisionOverride: String, CaseIterable, Codable, Identifiable {
    case auto = "Auto"
    case quarter = "1/4"
    case eighth = "1/8"
    case sixteenth = "1/16"

    public var id: String { rawValue }
}

/// Instant Half-Time / Normal / Double-Time feel multiplier.
public enum TimeFeelMode: String, CaseIterable, Codable, Identifiable {
    case halfTime = "½×"
    case normal = "1×"
    case doubleTime = "2×"

    public var id: String { rawValue }
}

/// Per-slot fill orchestration character (including Silent Stop).
public enum FillCharacterOverride: String, CaseIterable, Codable, Identifiable {
    case auto = "Auto"
    case snare = "Snare"
    case tomCascade = "Toms"
    case linearKS = "Linear"
    case buildRoll = "Build"
    case silentStop = "Stop"

    public var id: String { rawValue }
}

/// Controls how often Crash downbeats fire.
public enum CrashPlacementMode: String, CaseIterable, Codable, Identifiable {
    case auto = "Auto"
    case off = "Off"
    case bar1 = "Bar 1"
    case every4 = "4 Bars"
    case every2 = "2 Bars"

    public var id: String { rawValue }
}

/// Per-block exit transition behavior in Song Mode (ONLY active in Song Mode).
public enum SongTransitionStyle: String, CaseIterable, Codable, Identifiable {
    case auto = "Auto Smart"
    case bigFill = "Big Fill"
    case dropStop1Beat = "1-Beat Drop Stop"
    case dropStop2Beats = "2-Beat Drop Stop"
    case turnaround = "Turnaround"
    case direct = "Direct"

    public var id: String { rawValue }
}

/// One of the 20 renameable pattern slots (Requirement 12).
public struct PatternSlotState: Codable, Equatable, Identifiable {
    public let index: Int              // 0...19
    public var id: Int { index }
    public var name: String
    public var genre: DrumGenre
    public var drummerId: String
    public var patternId: String
    public var macros: MacroSettings
    public var variantSeed: UInt64     // 0 = original pattern; >0 = Regenerate variant
    public var variantCounter: Int     // Human-readable counter (0 = ORIG, 1, 2, ...)
    public var mutedGroups: Set<DrumPartGroup>
    public var customKS: CustomKickSnareOverride
    public var leadHand: LeadHandOverride
    public var handRate: HandSubdivisionOverride
    public var timeFeel: TimeFeelMode
    public var fillType: FillCharacterOverride
    public var crashPlacement: CrashPlacementMode
    public var flamsEnabled: Bool
    public var kickSnareLocked: Bool               // v1.5.0: Lock K/S Groove Hybridizer
    public var lockedKickSnareSourceName: String?  // Source label of locked Kick & Snare

    public init(index: Int,
                name: String,
                genre: DrumGenre = .rock,
                drummerId: String = "rock_0",
                patternId: String? = nil,
                macros: MacroSettings? = nil,
                variantSeed: UInt64 = 0,
                variantCounter: Int = 0,
                mutedGroups: Set<DrumPartGroup> = [],
                customKS: CustomKickSnareOverride = CustomKickSnareOverride(),
                leadHand: LeadHandOverride = .auto,
                handRate: HandSubdivisionOverride = .auto,
                timeFeel: TimeFeelMode = .normal,
                fillType: FillCharacterOverride = .auto,
                crashPlacement: CrashPlacementMode = .auto,
                flamsEnabled: Bool = true,
                kickSnareLocked: Bool = false,
                lockedKickSnareSourceName: String? = nil) {
        self.index = index
        self.name = name
        self.genre = genre
        self.drummerId = drummerId
        let defaultPat = patternId ?? PatternLibrary.shared.defaultPatternId(for: genre, drummerId: drummerId)
        self.patternId = defaultPat
        self.macros = macros ?? PatternLibrary.shared.pattern(id: defaultPat).defaultMacros
        self.variantSeed = variantSeed
        self.variantCounter = variantCounter
        self.mutedGroups = mutedGroups
        self.customKS = customKS
        self.leadHand = leadHand
        self.handRate = handRate
        self.timeFeel = timeFeel
        self.fillType = fillType
        self.crashPlacement = crashPlacement
        self.flamsEnabled = flamsEnabled
        self.kickSnareLocked = kickSnareLocked
        self.lockedKickSnareSourceName = lockedKickSnareSourceName
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.index = try c.decode(Int.self, forKey: .index)
        self.name = try c.decode(String.self, forKey: .name)
        self.genre = try c.decode(DrumGenre.self, forKey: .genre)
        self.drummerId = try c.decode(String.self, forKey: .drummerId)
        self.patternId = try c.decode(String.self, forKey: .patternId)
        self.macros = try c.decode(MacroSettings.self, forKey: .macros)
        self.variantSeed = try c.decodeIfPresent(UInt64.self, forKey: .variantSeed) ?? 0
        self.variantCounter = try c.decodeIfPresent(Int.self, forKey: .variantCounter) ?? 0
        self.mutedGroups = try c.decodeIfPresent(Set<DrumPartGroup>.self, forKey: .mutedGroups) ?? []
        self.customKS = try c.decodeIfPresent(CustomKickSnareOverride.self, forKey: .customKS) ?? CustomKickSnareOverride()
        self.leadHand = try c.decodeIfPresent(LeadHandOverride.self, forKey: .leadHand) ?? .auto
        self.handRate = try c.decodeIfPresent(HandSubdivisionOverride.self, forKey: .handRate) ?? .auto
        self.timeFeel = try c.decodeIfPresent(TimeFeelMode.self, forKey: .timeFeel) ?? .normal
        self.fillType = try c.decodeIfPresent(FillCharacterOverride.self, forKey: .fillType) ?? .auto
        self.crashPlacement = try c.decodeIfPresent(CrashPlacementMode.self, forKey: .crashPlacement) ?? .auto
        self.flamsEnabled = try c.decodeIfPresent(Bool.self, forKey: .flamsEnabled) ?? true
        self.kickSnareLocked = try c.decodeIfPresent(Bool.self, forKey: .kickSnareLocked) ?? false
        self.lockedKickSnareSourceName = try c.decodeIfPresent(String.self, forKey: .lockedKickSnareSourceName)
    }

    public static func defaultTwentySlots() -> [PatternSlotState] {
        let names = [
            "Intro", "Verse 1", "Pre-Chorus", "Chorus 1",
            "Verse 2", "Pre-Chorus 2", "Chorus 2", "Bridge",
            "Solo", "Breakdown", "Chorus 3", "Outro",
            "Slot 13", "Slot 14", "Slot 15", "Slot 16",
            "Slot 17", "Slot 18", "Slot 19", "Slot 20"
        ]
        let defaultPatterns: [(Int, Double, Double)] = [
            (0, 0.32, 0.46), // Intro
            (1, 0.45, 0.58), // Verse 1
            (3, 0.56, 0.72), // Pre-Chorus
            (2, 0.62, 0.84), // Chorus 1
            (4, 0.50, 0.62), // Verse 2
            (5, 0.60, 0.76), // Pre-Chorus 2
            (6, 0.68, 0.88), // Chorus 2
            (7, 0.54, 0.66), // Bridge
            (8, 0.72, 0.86), // Solo
            (9, 0.28, 0.40), // Breakdown
            (10, 0.74, 0.92), // Chorus 3
            (11, 0.36, 0.52), // Outro
        ]
        let rockGenrePatterns = PatternLibrary.shared.genrePatterns(for: .rock)
        return (0..<20).map { idx in
            let patIdx = idx < defaultPatterns.count ? defaultPatterns[idx].0 : (idx % rockGenrePatterns.count)
            let pat = rockGenrePatterns[patIdx]
            var m = pat.defaultMacros
            if idx < defaultPatterns.count {
                m.xyComplexity = defaultPatterns[idx].1
                m.xyIntensity = defaultPatterns[idx].2
            }
            return PatternSlotState(
                index: idx,
                name: names[idx],
                genre: .rock,
                drummerId: "rock_0",
                patternId: pat.id,
                macros: m
            )
        }
    }
}

/// Whether a Song Mode block plays a pattern slot or acts as a dedicated Suspense Break / Pickup Fill.
public enum SongBlockKind: String, Codable, Equatable {
    case pattern = "pattern"
    case breakFill = "breakFill"
}

/// Exact beat length for a Song Mode Break / Fill block (1 beat, 2 beats, 1 bar, or 2 bars).
public enum BreakDuration: Int, CaseIterable, Codable, Identifiable {
    case oneBeat = 1
    case twoBeats = 2
    case oneBar = 4
    case twoBars = 8

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .oneBeat: return "1 Beat"
        case .twoBeats: return "2 Beats"
        case .oneBar: return "1 Bar"
        case .twoBars: return "2 Bars"
        }
    }
}

/// How a Song Mode Break / Fill block begins on Beat 1.
public enum BreakEntryHit: String, CaseIterable, Codable, Identifiable {
    case silence = "Silence"
    case stopHit = "Stop Hit"

    public var id: String { rawValue }
}

/// How many beats of pickup fill play at the end of a Song Mode Break / Fill block before the next section.
public enum BreakPickupFill: Int, CaseIterable, Codable, Identifiable {
    case none = 0
    case last1Beat = 1
    case last2Beats = 2
    case last3Beats = 3
    case fullFill = 4

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .none: return "No Fill (Rest)"
        case .last1Beat: return "Last 1 Beat"
        case .last2Beats: return "Last 2 Beats"
        case .last3Beats: return "Last 3 Beats"
        case .fullFill: return "Full Bar Fill"
        }
    }
}

/// Full per-block Crash override inside Song Mode.
public enum SongBlockCrashMode: String, CaseIterable, Codable, Identifiable {
    case auto = "Auto"
    case beat1 = "Beat 1"
    case every4Bars = "4 Bars"
    case every2Bars = "2 Bars"
    case off = "Off"

    public var id: String { rawValue }
}

/// A single arranged block in Song Mode (Requirement 13 + v1.8.0 Break/Fill & per-block Crash).
public struct SongBlock: Codable, Equatable, Identifiable {
    public var id: UUID
    public var kind: SongBlockKind
    public var slotIndex: Int       // 0...19 referencing PatternSlotState (used for pattern blocks)
    public var bars: Int            // 1, 2, 4, 8, 12, 16 (used for pattern blocks)
    public var sectionRole: SongSectionRole
    public var transitionStyle: SongTransitionStyle
    public var crescendo: Bool      // Progressive bar-by-bar Build / Crescendo swell across this block
    public var crashMode: SongBlockCrashMode
    public var breakDuration: BreakDuration
    public var breakEntry: BreakEntryHit
    public var breakPickupFill: BreakPickupFill
    public var breakFillStyle: FillCharacterOverride

    public var durationBeats: Double {
        kind == .breakFill ? Double(breakDuration.rawValue) : Double(bars) * 4.0
    }

    public init(id: UUID = UUID(),
                kind: SongBlockKind = .pattern,
                slotIndex: Int = 0,
                bars: Int = 4,
                sectionRole: SongSectionRole = .verse,
                transitionStyle: SongTransitionStyle = .auto,
                crescendo: Bool = false,
                crashMode: SongBlockCrashMode = .auto,
                breakDuration: BreakDuration = .oneBar,
                breakEntry: BreakEntryHit = .silence,
                breakPickupFill: BreakPickupFill = .last2Beats,
                breakFillStyle: FillCharacterOverride = .auto) {
        self.id = id
        self.kind = kind
        self.slotIndex = max(0, min(19, slotIndex))
        self.bars = max(1, min(32, bars))
        self.sectionRole = sectionRole
        self.transitionStyle = transitionStyle
        self.crescendo = crescendo
        self.crashMode = crashMode
        self.breakDuration = breakDuration
        self.breakEntry = breakEntry
        self.breakPickupFill = breakPickupFill
        self.breakFillStyle = breakFillStyle
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.kind = try c.decodeIfPresent(SongBlockKind.self, forKey: .kind) ?? .pattern
        self.slotIndex = try c.decodeIfPresent(Int.self, forKey: .slotIndex) ?? 0
        self.bars = try c.decodeIfPresent(Int.self, forKey: .bars) ?? 4
        self.sectionRole = try c.decodeIfPresent(SongSectionRole.self, forKey: .sectionRole) ?? .verse
        self.transitionStyle = try c.decodeIfPresent(SongTransitionStyle.self, forKey: .transitionStyle) ?? .auto
        self.crescendo = try c.decodeIfPresent(Bool.self, forKey: .crescendo) ?? false
        self.crashMode = try c.decodeIfPresent(SongBlockCrashMode.self, forKey: .crashMode) ?? .auto
        self.breakDuration = try c.decodeIfPresent(BreakDuration.self, forKey: .breakDuration) ?? .oneBar
        self.breakEntry = try c.decodeIfPresent(BreakEntryHit.self, forKey: .breakEntry) ?? .silence
        self.breakPickupFill = try c.decodeIfPresent(BreakPickupFill.self, forKey: .breakPickupFill) ?? .last2Beats
        self.breakFillStyle = try c.decodeIfPresent(FillCharacterOverride.self, forKey: .breakFillStyle) ?? .auto
    }
}

public struct SongArrangement: Codable, Equatable {
    public var isEnabled: Bool
    public var loopSong: Bool
    public var smartTransitions: Bool  // Active ONLY when Song Mode is enabled
    public var blocks: [SongBlock]

    public init(isEnabled: Bool = false,
                loopSong: Bool = true,
                smartTransitions: Bool = true,
                blocks: [SongBlock]? = nil) {
        self.isEnabled = isEnabled
        self.loopSong = loopSong
        self.smartTransitions = smartTransitions
        self.blocks = blocks ?? [
            SongBlock(slotIndex: 0, bars: 4, sectionRole: .intro),
            SongBlock(slotIndex: 1, bars: 8, sectionRole: .verse),
            SongBlock(slotIndex: 2, bars: 4, sectionRole: .preChorus),
            SongBlock(slotIndex: 3, bars: 8, sectionRole: .chorus),
            SongBlock(slotIndex: 4, bars: 8, sectionRole: .verse),
            SongBlock(slotIndex: 6, bars: 8, sectionRole: .chorus),
            SongBlock(slotIndex: 11, bars: 4, sectionRole: .outro)
        ]
    }

    public var totalBeats: Double {
        blocks.reduce(0.0) { $0 + $1.durationBeats }
    }

    public var totalBars: Int {
        Int(ceil(totalBeats / 4.0))
    }

    public var formattedDurationLabel: String {
        let total = Int(totalBeats.rounded())
        let wholeBars = total / 4
        let remBeats = total % 4
        if remBeats == 0 {
            return "\(wholeBars) bars"
        }
        return "\(wholeBars) bars · \(remBeats)b"
    }
}

/// Complete saveable overall preset / DAW fullState payload (Requirement 15).
public struct DrumXYPreset: Codable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var createdAt: Date
    public var drummerEnabled: Bool
    public var activeSlotIndex: Int
    public var exportBarCount: Int     // 4 or 8
    public var slots: [PatternSlotState]
    public var song: SongArrangement
    public var kitMap: KitMap

    public init(id: UUID = UUID(),
                name: String = "Default Session",
                createdAt: Date = Date(),
                drummerEnabled: Bool = true,
                activeSlotIndex: Int = 1,
                exportBarCount: Int = 4,
                slots: [PatternSlotState] = PatternSlotState.defaultTwentySlots(),
                song: SongArrangement = SongArrangement(),
                kitMap: KitMap = KitMap.oneShotDefault()) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.drummerEnabled = drummerEnabled
        self.activeSlotIndex = max(0, min(19, activeSlotIndex))
        self.exportBarCount = (exportBarCount == 8) ? 8 : 4
        self.slots = slots
        self.song = song
        self.kitMap = kitMap
    }
}

/// Visual 4-bar (64-step) or 8-bar (128-step) grid representation rendered in the Sequencer UI.
public struct SequencerStepGrid: Equatable {
    public var barCount: Int
    public var stepCount: Int { barCount * 16 }
    /// Keyed by DrumPartGroup -> stepCount velocity levels (0 = off, 1...127 = hit velocity)
    public var lanes: [DrumPartGroup: [Int]]
    /// Step indices belonging to a generated fill or silent-stop zone (highlighted in Sequencer).
    public var fillStepIndices: Set<Int>

    public static let empty = SequencerStepGrid(barCount: 4, lanes: [:], fillStepIndices: [])
}
