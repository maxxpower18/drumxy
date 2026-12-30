import Foundation

/// Compact 32-step (2-bar, 16th-note) musical blueprint for a named pattern.
public enum HatMode: String, Codable {
    case quarter
    case eighth
    case eighthAccent
    case offbeatOpen
    case sixteenth
    case sixteenthPush
    case looseWash
    case pedalChug
    case rideEighth
    case rideBellDrive
    case blastRide
    case floorTomDrive
    case discoBark
    case trapRolls
}

public enum FillStyle: String, Codable {
    case classicRock
    case heavyDoubleKick
    case indieLinear
    case popSnappy
    case postPunkTom
    case grungeSlam
    case blackMetalBlast
    case gothicCrescendo
    case synthTomRun
    case industrialStomp
    case edmBuild
    case percussionRoll
}

public struct DrumPatternDefinition: Identifiable, Equatable {
    public let id: String
    public let genre: DrumGenre
    public let drummerId: String?   // nil = shared Genre Pattern (15 per genre); non-nil = Drummer-Unique (15 per drummer)
    public let indexInGroup: Int    // 0...14
    public let name: String
    public let feelTag: String      // e.g. "4/4 Straight", "Half-Time", "Motorik", "Blast"
    public let kickSteps: [Int]     // 32 steps: 0=off, 1=ghost/pickup, 2=medium, 3=primary
    public let snareSteps: [Int]    // 32 steps: 0=off, 1=ghost, 2=medium, 3=backbeat/accent
    public let tomHighSteps: [Int]  // 32 steps
    public let tomMidSteps: [Int]   // 32 steps
    public let tomFloorSteps: [Int] // 32 steps
    public let crashSteps: [Int]    // 32 steps
    public let hatMode: HatMode
    public let fillStyle: FillStyle
    public let defaultMacros: MacroSettings

    public var isDrummerUnique: Bool { drummerId != nil }
}

/// Holds the full 780-pattern catalog:
/// 13 Genres x (15 Genre Patterns + 3 Drummers x 15 Drummer-Unique Patterns) = 780 named patterns.
public final class PatternLibrary {
    public static let shared = PatternLibrary()

    private let allPatterns: [DrumPatternDefinition]
    private let byId: [String: DrumPatternDefinition]
    private let genreMap: [DrumGenre: [DrumPatternDefinition]]
    private let drummerMap: [String: [DrumPatternDefinition]]

    private init() {
        var built: [DrumPatternDefinition] = []
        built.reserveCapacity(780)

        for genre in DrumGenre.allCases {
            // 15 Genre Patterns
            let gPats = PatternLibrary.buildGenrePatterns(for: genre)
            built.append(contentsOf: gPats)

            // 3 Drummers x 15 Unique Drummer Patterns
            for drummer in DrummerCatalog.drummers(for: genre) {
                let dPats = PatternLibrary.buildDrummerPatterns(for: drummer)
                built.append(contentsOf: dPats)
            }
        }

        self.allPatterns = built
        var idDict: [String: DrumPatternDefinition] = [:]
        var gDict: [DrumGenre: [DrumPatternDefinition]] = [:]
        var dDict: [String: [DrumPatternDefinition]] = [:]

        for p in built {
            idDict[p.id] = p
            if let did = p.drummerId {
                dDict[did, default: []].append(p)
            } else {
                gDict[p.genre, default: []].append(p)
            }
        }

        self.byId = idDict
        self.genreMap = gDict
        self.drummerMap = dDict
    }

    public func genrePatterns(for genre: DrumGenre) -> [DrumPatternDefinition] {
        genreMap[genre] ?? []
    }

    public func drummerPatterns(for drummerId: String) -> [DrumPatternDefinition] {
        drummerMap[drummerId] ?? []
    }

    public func defaultPatternId(for genre: DrumGenre, drummerId: String) -> String {
        genrePatterns(for: genre).first?.id ?? allPatterns[0].id
    }

    public func pattern(id: String) -> DrumPatternDefinition {
        byId[id] ?? allPatterns[0]
    }

    public var totalPatternCount: Int { allPatterns.count }

    // MARK: - Step Mask Parsing Helper
    // Parses compact 16-char or 32-char step strings: '.'=0, 'g'=1(ghost), 'm'=2(med), 'X'=3(accent)
    private static func parse32(_ s: String) -> [Int] {
        let chars = Array(s.filter { !$0.isWhitespace && $0 != "|" })
        var out = Array(repeating: 0, count: 32)
        guard !chars.isEmpty else { return out }
        for i in 0..<32 {
            let c = chars[i % chars.count]
            switch c {
            case "X", "x", "3": out[i] = 3
            case "m", "o", "2": out[i] = 2
            case "g", "1":      out[i] = 1
            default:            out[i] = 0
            }
        }
        return out
    }

    private struct PatternSeed {
        let name: String
        let feel: String
        let kick: String
        let snare: String
        let hat: HatMode
        let tomH: String
        let tomM: String
        let tomF: String
        let crash: String
        let x: Double
        let y: Double
        let swing: Double
        let ghost: Double

        init(_ name: String,
             _ feel: String,
             k: String,
             s: String,
             h: HatMode,
             th: String = "................",
             tm: String = "................",
             tf: String = "................",
             cr: String = "X...............................",
             x: Double = 0.50,
             y: Double = 0.65,
             swing: Double = 0.0,
             ghost: Double = 0.28) {
            self.name = name
            self.feel = feel
            self.kick = k
            self.snare = s
            self.hat = h
            self.tomH = th
            self.tomM = tm
            self.tomF = tf
            self.crash = cr
            self.x = x
            self.y = y
            self.swing = swing
            self.ghost = ghost
        }
    }

    private static func fillStyle(for genre: DrumGenre) -> FillStyle {
        switch genre {
        case .rock: return .classicRock
        case .heavyRock: return .heavyDoubleKick
        case .indieRock: return .indieLinear
        case .indiePop: return .popSnappy
        case .postPunk: return .postPunkTom
        case .popRock: return .popSnappy
        case .grunge: return .grungeSlam
        case .blackMetal: return .blackMetalBlast
        case .gothicMetal: return .gothicCrescendo
        case .synthpop: return .synthTomRun
        case .industrial: return .industrialStomp
        case .edm: return .edmBuild
        case .percussion: return .percussionRoll
        }
    }

    // MARK: - 15 Genre Patterns per Genre (12 x 15 = 180)
    private static func buildGenrePatterns(for genre: DrumGenre) -> [DrumPatternDefinition] {
        let seeds = genreSeeds(for: genre)
        let fStyle = fillStyle(for: genre)
        let baseHum: Double = genre.isElectronicLeaning ? 0.08 : 0.32
        return seeds.enumerated().map { idx, seed in
            let macros = MacroSettings(
                xyComplexity: seed.x,
                xyIntensity: seed.y,
                humanize: baseHum,
                swing: seed.swing,
                fillAmount: 0.36,
                fillComplexity: 0.46,
                ghostNotes: seed.ghost
            )
            return DrumPatternDefinition(
                id: "g_\(genre.rawValue)_\(idx)",
                genre: genre,
                drummerId: nil,
                indexInGroup: idx,
                name: seed.name,
                feelTag: seed.feel,
                kickSteps: parse32(seed.kick),
                snareSteps: parse32(seed.snare),
                tomHighSteps: parse32(seed.tomH),
                tomMidSteps: parse32(seed.tomM),
                tomFloorSteps: parse32(seed.tomF),
                crashSteps: parse32(seed.crash),
                hatMode: seed.hat,
                fillStyle: fStyle,
                defaultMacros: macros
            )
        }
    }

    // MARK: - 15 Unique Patterns per Drummer (36 x 15 = 540)
    private static func buildDrummerPatterns(for drummer: DrummerProfile) -> [DrumPatternDefinition] {
        let baseSeeds = genreSeeds(for: drummer.genre)
        let names = drummerUniqueNames(for: drummer)
        let fStyle = fillStyle(for: drummer.genre)
        let t = drummer.traits

        return (0..<15).map { idx in
            // Pair each drummer-unique pattern with a distinct rhythmic mutation + signature feel
            let src = baseSeeds[(idx * 7 + drummer.indexInGenre * 5 + 3) % baseSeeds.count]
            var k = parse32(src.kick)
            var s = parse32(src.snare)
            var th = parse32(src.tomH)
            var tm = parse32(src.tomM)
            var tf = parse32(src.tomF)
            var cr = parse32(src.crash)
            var hat = src.hat

            // Deterministic musical signature transformations per drummer index & pattern index
            let sig = (drummer.indexInGenre * 17 + idx * 13) % 15
            switch drummer.indexInGenre {
            case 0:
                // Drummer 1: Strong pocket + pickup variations + tom turnarounds
                if idx % 3 == 0 { k[14] = max(k[14], 2); k[30] = max(k[30], 2) }
                if idx % 4 == 1 { k[10] = max(k[10], 3); k[26] = max(k[26], 2) }
                if idx % 5 == 2 { tf[28] = 2; tf[30] = 3 }
                if idx % 2 == 1 { s[7] = max(s[7], 1); s[23] = max(s[23], 1) }
                if sig % 4 == 0 && t.ridePreference > 0.45 { hat = .rideEighth }
            case 1:
                // Drummer 2: Syncopated kicks, nuanced snare ghosts, linear accents
                if idx % 2 == 0 { k[6] = max(k[6], 2); k[22] = max(k[22], 2) }
                if idx % 3 == 1 { s[15] = max(s[15], 1); s[31] = max(s[31], 2) }
                if idx % 4 == 2 { k[3] = max(k[3], 2); k[19] = max(k[19], 2) }
                if idx % 5 == 3 { tm[26] = 2; tf[29] = 2 }
                if t.ghostAffinity > 0.45 { s[9] = max(s[9], 1); s[25] = max(s[25], 1) }
                if sig % 3 == 1 && hat == .eighth { hat = .sixteenth }
            default:
                // Drummer 3: High-character phrasing, floor-tom drives, offbeat hat lifts & crash hooks
                if idx % 2 == 0 { tf[0] = max(tf[0], 2); tf[8] = max(tf[8], 2); tf[16] = max(tf[16], 2); tf[24] = max(tf[24], 2) }
                if idx % 3 == 0 { k[11] = max(k[11], 2); k[27] = max(k[27], 3) }
                if idx % 4 == 1 { th[28] = 2; tm[30] = 2 }
                if idx % 5 == 0 { cr[16] = 2 }
                if sig % 3 == 2 && t.hatOpenness > 0.5 { hat = .looseWash }
                else if sig % 4 == 1 && drummer.genre == .edm { hat = .trapRolls }
            }

            // Extra genre-authentic signature twists
            if drummer.genre == .blackMetal && idx >= 10 {
                // High-intensity blast / tremolo variants
                for step in stride(from: 0, to: 32, by: 2) { k[step] = 3 }
                if idx % 2 == 0 {
                    for step in stride(from: 1, to: 32, by: 2) { s[step] = 3 }
                    hat = .blastRide
                }
            } else if drummer.genre == .edm && idx % 3 == 2 {
                // Four-on-the-floor lock with offbeat hats
                for beat in stride(from: 0, to: 32, by: 4) { k[beat] = 3 }
                hat = (idx % 2 == 0) ? .offbeatOpen : .sixteenthPush
            } else if drummer.genre == .postPunk && idx % 3 == 1 {
                // Floor-tom tribal accenting
                for step in [0, 6, 8, 14, 16, 22, 24, 30] { tf[step] = max(tf[step], 2) }
            } else if drummer.genre == .percussion {
                // Tailor drummer-unique percussion patterns to each world tradition
                switch drummer.indexInGenre {
                case 0: // Tariq Haddad — Middle Eastern (Darbuka / Maqsum / Baladi doum-tek-ka)
                    k[0] = 3; k[6] = max(k[6], 2); k[16] = 3; k[22] = max(k[22], 2)
                    th[2] = max(th[2], 2); th[10] = max(th[10], 2); th[18] = max(th[18], 2); th[26] = max(th[26], 2)
                    s[12] = max(s[12], 2); s[15] = max(s[15], 1); s[28] = max(s[28], 2); s[31] = max(s[31], 1)
                    if idx % 3 == 0 { hat = .sixteenth }
                case 1: // Maeve Brennan — Folk (Bodhrán / Frame Drum lilt)
                    tf[0] = 3; tf[6] = max(tf[6], 2); tf[8] = max(tf[8], 2); tf[16] = 3; tf[24] = max(tf[24], 2)
                    tm[4] = max(tm[4], 2); tm[12] = max(tm[12], 2); tm[20] = max(tm[20], 2); tm[28] = max(tm[28], 2)
                    hat = (idx % 2 == 0) ? .floorTomDrive : .pedalChug
                default: // Kenji Sato — Asian (Taiko Odaiko + Shime-daiko interlocking rolls)
                    k[0] = 3; tf[0] = 3; tf[8] = max(tf[8], 3); k[16] = 3; tf[16] = 3
                    th[4] = max(th[4], 2); th[6] = max(th[6], 2); th[12] = max(th[12], 3); th[14] = max(th[14], 2)
                    tm[24] = max(tm[24], 3); tm[26] = max(tm[26], 2); tf[28] = max(tf[28], 3)
                    if idx % 3 == 1 { cr[0] = 3; cr[16] = 2 }
                    hat = (idx % 2 == 0) ? .floorTomDrive : .quarter
                }
            }

            let macros = MacroSettings(
                xyComplexity: min(0.92, max(0.18, (src.x + t.defaultX) * 0.5 + Double(idx % 5 - 2) * 0.05)),
                xyIntensity: min(0.94, max(0.24, (src.y + t.defaultY) * 0.5 + Double(idx % 4 - 1) * 0.05)),
                humanize: t.defaultHumanize,
                swing: max(src.swing, t.defaultSwing),
                fillAmount: t.defaultFillAmount,
                fillComplexity: t.defaultFillComplexity,
                ghostNotes: max(src.ghost, t.defaultGhostNotes)
            )

            return DrumPatternDefinition(
                id: "d_\(drummer.id)_\(idx)",
                genre: drummer.genre,
                drummerId: drummer.id,
                indexInGroup: idx,
                name: names[idx],
                feelTag: "\(drummer.name.split(separator: " ").first ?? "") Sig",
                kickSteps: k,
                snareSteps: s,
                tomHighSteps: th,
                tomMidSteps: tm,
                tomFloorSteps: tf,
                crashSteps: cr,
                hatMode: hat,
                fillStyle: fStyle,
                defaultMacros: macros
            )
        }
    }

    // MARK: - 180 Hand-Crafted Genre Pattern Blueprints (15 per Genre)
    private static func genreSeeds(for genre: DrumGenre) -> [PatternSeed] {
        switch genre {
        case .rock:
            return [
                PatternSeed("Classic Backbeat", "4/4 Straight", k: "X.......X.......|X.......X.m.....", s: "....X.......X...|....X.......X...", h: .eighth, x: 0.40, y: 0.65),
                PatternSeed("Driving Eighths", "4/4 Push", k: "X...m...X.X.....|X.......X.X...m.", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.52, y: 0.72),
                PatternSeed("Arena Chorus", "4/4 Big", k: "X.....X.X.......|X.....X.X..m....", s: "....X.......X...|....X.......X...", h: .looseWash, cr: "X...............X...............", x: 0.58, y: 0.82),
                PatternSeed("Pocket Syncopation", "4/4 Groove", k: "X..m....X.....m.|X..m...mX.......", s: "....X..g....X...|....X..g....X..g", h: .eighth, x: 0.54, y: 0.62, ghost: 0.42),
                PatternSeed("Half-Time Anthem", "Half-Time", k: "X.......m...X...|X.......m.......", s: "........X.......|........X.....g.", h: .looseWash, x: 0.46, y: 0.76),
                PatternSeed("Four-on-the-Floor Rock", "4/4 Drive", k: "X...X...X...X...|X...X...X...X.m.", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.50, y: 0.74),
                PatternSeed("Ride Chorus Glide", "4/4 Ride", k: "X.....m.X.m.....|X.....m.X.......", s: "....X.......X...|....X.......X..g", h: .rideEighth, x: 0.56, y: 0.74),
                PatternSeed("Blues Rock Shuffle", "Swung", k: "X.....m.X.......|X.....m.X...m...", s: "....X..g....X...|....X..g....X...", h: .eighth, x: 0.48, y: 0.66, swing: 0.42, ghost: 0.36),
                PatternSeed("Double Kick Hook", "4/4 Punch", k: "X.m.....X.X.....|X.m.....X.X...m.", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.60, y: 0.76),
                PatternSeed("Floor Tom Verse", "Tom Groove", k: "X.......X.......|X.....m.X.......", s: "....X.......X...|....X.......X...", h: .floorTomDrive, tf: "X.m.X.m.X.m.X.m.|X.m.X.m.X.m.X.m.", x: 0.46, y: 0.64),
                PatternSeed("Tight 16th Verse", "16th Hat", k: "X.......X..m....|X.....m.X.......", s: "....X..g....X.g.|....X..g....X...", h: .sixteenth, x: 0.56, y: 0.54, ghost: 0.48),
                PatternSeed("Offbeat Rock Lift", "Syncopated", k: "X.....X...X.....|X.....X...X...m.", s: "....X.......X...|....X.......X...", h: .offbeatOpen, x: 0.58, y: 0.70),
                PatternSeed("Quarter Note Stomp", "4/4 Heavy", k: "X.......X.X.....|X.......X.X.....", s: "....X.......X...|....X.......X...", h: .quarter, x: 0.36, y: 0.76),
                PatternSeed("Linear Turnaround", "16th Sync", k: "X..m..m.X.......|X..m..m.X....m..", s: "....X..g...gX...|....X..g...gX.g.", h: .sixteenthPush, x: 0.68, y: 0.66, ghost: 0.52),
                PatternSeed("Ride Bell Push", "4/4 Climax", k: "X.m...X.X.m.....|X.m...X.X.m...m.", s: "....X.......X...|....X.......X...", h: .rideBellDrive, cr: "X...............X...............", x: 0.64, y: 0.84)
            ]

        case .heavyRock:
            return [
                PatternSeed("Riff Stomper", "4/4 Heavy", k: "X.m.....X.X.....|X.m.....X.X.....", s: "....X.......X...|....X.......X...", h: .looseWash, x: 0.50, y: 0.82),
                PatternSeed("Gallop Engine", "Gallop", k: "X..mX...X..mX...|X..mX...X..mX.m.", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.64, y: 0.84),
                PatternSeed("Sludge Half-Time", "Half-Time", k: "X..m....m..mX...|X..m....m.......", s: "........X.......|........X.......", h: .looseWash, x: 0.44, y: 0.84),
                PatternSeed("Double Bass March", "16th Kick", k: "X.X.X.m.X.X.X.m.|X.X.X.m.X.X.X.X.", s: "....X.......X...|....X.......X...", h: .rideBellDrive, x: 0.72, y: 0.88),
                PatternSeed("Desert Swing", "Swung Heavy", k: "X.....X.X.......|X.....X.X..m....", s: "....X..g....X...|....X..g....X...", h: .looseWash, x: 0.48, y: 0.78, swing: 0.34),
                PatternSeed("Floor Tom Thunder", "Tom Heavy", k: "X.......X.X.....|X.....X.X.......", s: "....X.......X...|....X.......X...", h: .floorTomDrive, tf: "X.X.X.X.X.X.X.X.|X.X.X.X.X.X.X.X.", x: 0.52, y: 0.82),
                PatternSeed("Syncopated Breakdown", "Chug", k: "X..X..X...X.X...|X..X..X.....X...", s: "........X.......|........X.......", h: .quarter, cr: "X...X...X...X...|X...X...X...X...", x: 0.56, y: 0.90),
                PatternSeed("Bell Rider", "Ride Bell", k: "X.....X.X.X.....|X.....X.X.X...m.", s: "....X.......X...|....X.......X...", h: .rideBellDrive, x: 0.58, y: 0.82),
                PatternSeed("Power Triplet Push", "Swung Drive", k: "X...m...X...m...|X...m...X.X.....", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.54, y: 0.80, swing: 0.30),
                PatternSeed("Snare Barrage Intro", "Build", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X...X.X.X.X.", h: .looseWash, x: 0.62, y: 0.86),
                PatternSeed("Open Hat Thrasher", "Fast Drive", k: "X.m.X...X.m.X...|X.m.X...X.m.X.m.", s: "....X.......X...|....X.......X...", h: .looseWash, x: 0.66, y: 0.88),
                PatternSeed("Mid-Tempo Crusher", "4/4 Groove", k: "X.......X..mX...|X.....m.X.......", s: "....X..g....X...|....X..g....X...", h: .eighthAccent, x: 0.48, y: 0.78, ghost: 0.30),
                PatternSeed("Tom Cascade Groove", "Tribal", k: "X.....X.X.......|X.....X.X.......", s: "....X.......X...|....X.......X...", h: .quarter, tm: "..m.......m.....", tf: "......X.......X.", x: 0.58, y: 0.80),
                PatternSeed("Drop-D Bounce", "Sync Heavy", k: "X..m..X...m.X...|X..m..X...X.....", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.62, y: 0.82),
                PatternSeed("Final Chorus Wall", "Climax", k: "X.X...X.X.X...X.|X.X...X.X.X.X...", s: "....X.......X...|....X.......X...", h: .looseWash, cr: "X.......X.......X.......X.......", x: 0.74, y: 0.92)
            ]

        case .indieRock:
            return [
                PatternSeed("Garage Stride", "4/4 Bright", k: "X.......X.X.....|X.......X.X...m.", s: "....X.......X...|....X.......X...", h: .eighth, x: 0.46, y: 0.62),
                PatternSeed("Angular Disco-Rock", "Offbeat", k: "X...X...X...X...|X...X...X..mX...", s: "....X.......X...|....X.......X...", h: .discoBark, x: 0.56, y: 0.68),
                PatternSeed("Bouncy Indie Verse", "Syncopated", k: "X..m....X..m....|X.....m.X..m....", s: "....X..g....X.g.|....X..g....X...", h: .eighth, x: 0.54, y: 0.56, ghost: 0.44),
                PatternSeed("Tom-Driven Anthem", "Floor Tom", k: "X.......X.......|X...m...X.......", s: "....X.......X...|....X.......X...", h: .floorTomDrive, tf: "X.m.X.m.X.m.X.m.|X.m.X.m.X.m.X.m.", x: 0.50, y: 0.66),
                PatternSeed("Shoegaze Wash", "Ride Wash", k: "X.....X...X.....|X.....X...X...m.", s: "....X.......X...|....X.......X...", h: .rideEighth, x: 0.48, y: 0.64),
                PatternSeed("Lo-Fi Tape Groove", "Laid Back", k: "X.......X..m....|X.....m...X.....", s: "....X..g....X..g|....X..g....X...", h: .eighth, x: 0.42, y: 0.48, swing: 0.14, ghost: 0.52),
                PatternSeed("Math-Lite Sync", "Angular", k: "X..X..m...X.....|X..X....m.X..m..", s: "....X..g....X...|....X.....g.X...", h: .sixteenthPush, x: 0.68, y: 0.60, ghost: 0.46),
                PatternSeed("Britpop Swager", "Swung 8th", k: "X.....m.X.X.....|X.....m.X.......", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.52, y: 0.68, swing: 0.18),
                PatternSeed("Two-Bar Push", "Driving", k: "X.m.....X...m...|X.m...m.X.X.....", s: "....X.......X...|....X.......X...", h: .sixteenth, x: 0.58, y: 0.64),
                PatternSeed("Hi-Hat Bark Hook", "Staccato", k: "X.......X.m.....|X..m....X.......", s: "....X.......X...|....X.......X..g", h: .offbeatOpen, x: 0.52, y: 0.60),
                PatternSeed("Half-Time Dream", "Half-Time", k: "X.....m...m.....|X.....m.....X...", s: "........X.......|........X..g....", h: .rideEighth, x: 0.40, y: 0.54, ghost: 0.40),
                PatternSeed("Jangle Pop Sprint", "Fast 8th", k: "X.m...X.X.......|X.m...X.X...m...", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.58, y: 0.68),
                PatternSeed("Rim & Ghost Pocket", "Intimate", k: "X.......X.....m.|X..m....X.......", s: "....m..g....m.g.|....m..g....m...", h: .sixteenth, x: 0.46, y: 0.44, ghost: 0.58),
                PatternSeed("Chorus Crash Bloom", "Anthem", k: "X...m.X.X...m...|X...m.X.X.X.....", s: "....X.......X...|....X.......X...", h: .looseWash, cr: "X...............X...............", x: 0.62, y: 0.78),
                PatternSeed("Post-Revival Closer", "Energetic", k: "X...X..mX...X...|X...X..mX.X.X...", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.66, y: 0.76)
            ]

        case .indiePop:
            return [
                PatternSeed("Bedroom Bounce", "4/4 Crisp", k: "X.....m.X.......|X.....m.X..m....", s: "....X.......X...|....X.......X...", h: .sixteenth, x: 0.46, y: 0.54, swing: 0.10),
                PatternSeed("Four-on-Floor Pop", "Dance Pop", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X.......X...", h: .offbeatOpen, x: 0.50, y: 0.64),
                PatternSeed("Sunlit Shuffle", "Swung 16th", k: "X..m....X.....m.|X..m....X.......", s: "....X..g....X...|....X..g....X..g", h: .sixteenth, x: 0.54, y: 0.56, swing: 0.22, ghost: 0.40),
                PatternSeed("Dreamwave Sway", "Mid-Tempo", k: "X.......m...X...|X.......m.......", s: "....X.......X...|....X.......X...", h: .eighth, x: 0.36, y: 0.46),
                PatternSeed("Indie Disco Lift", "Disco Hat", k: "X...X...X...X...|X...X..mX...X...", s: "....X.......X...|....X.......X...", h: .discoBark, x: 0.58, y: 0.66),
                PatternSeed("Syncopated Hook", "Pop Sync", k: "X..m..X...X.....|X..m..X.....m...", s: "....X.......X...|....X.......X...", h: .sixteenthPush, x: 0.60, y: 0.60),
                PatternSeed("Soft Ride Verse", "Warm", k: "X.......X..m....|X.....m.X.......", s: "....X..g....X...|....X..g....X...", h: .rideEighth, x: 0.42, y: 0.44, ghost: 0.44),
                PatternSeed("Half-Time Chill", "Half-Time", k: "X.....m.....m...|X.....m...X.....", s: "........X.......|........X..g....", h: .sixteenth, x: 0.44, y: 0.48, swing: 0.14),
                PatternSeed("Bossa-Indie Twist", "Syncopated", k: "X..m..X...m..X..|X..m..X...m.....", s: "....X..g....X.g.|....X..g....X...", h: .eighth, x: 0.58, y: 0.52, ghost: 0.42),
                PatternSeed("Bright Chorus Pop", "Upbeat", k: "X...X...X.m.X...|X...X...X.m.X.m.", s: "....X.......X...|....X.......X...", h: .eighthAccent, cr: "X...............X...............", x: 0.56, y: 0.72),
                PatternSeed("Tom Pre-Chorus", "Build", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X.......X...", h: .quarter, tf: "X.m.X.m.X.m.X.m.|X.m.X.m.X.m.X.m.", x: 0.52, y: 0.66),
                PatternSeed("Tight Funk-Pop", "16th Groove", k: "X..m...mX.....m.|X..m...mX..m....", s: "....X..g...gX...|....X..g...gX.g.", h: .sixteenthPush, x: 0.66, y: 0.60, swing: 0.16, ghost: 0.52),
                PatternSeed("Minimal Pulse", "Sparse", k: "X.......X.......|X.........X.....", s: "....X.......X...|....X.......X...", h: .quarter, x: 0.28, y: 0.46),
                PatternSeed("Double-Time Skip", "Energetic", k: "X.m...X...m.X...|X.m...X...m.X.m.", s: "....X.......X...|....X.......X...", h: .sixteenth, x: 0.64, y: 0.64),
                PatternSeed("Sparkle Climax", "Chorus", k: "X...X.m.X...X...|X...X.m.X.X.X...", s: "....X.......X...|....X.......X...", h: .offbeatOpen, cr: "X...............X...............", x: 0.66, y: 0.74)
            ]

        case .postPunk:
            return [
                PatternSeed("Motorik Autobahn", "Motorik", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X.......X...", h: .eighth, x: 0.46, y: 0.64),
                PatternSeed("Manchester Pulse", "Driving", k: "X.....X.X.......|X.....X.X.....m.", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.50, y: 0.66),
                PatternSeed("Floor Tom Ritual", "Tribal", k: "X.......X.......|X.......X...m...", s: "....X.......X...|....X.......X...", h: .floorTomDrive, tf: "X.X.m.X.X.X.m.X.|X.X.m.X.X.X.m.X.", x: 0.52, y: 0.68),
                PatternSeed("Coldwave Wire", "Dry 16th", k: "X..m....X..m....|X..m....X.......", s: "....X.......X...|....X.......X...", h: .sixteenth, x: 0.56, y: 0.62),
                PatternSeed("Disco-Punk Snap", "Offbeat", k: "X...X...X...X...|X...X...X..mX...", s: "....X.......X...|....X.......X...", h: .discoBark, x: 0.58, y: 0.70),
                PatternSeed("Gothic Bassline Lock", "Stark", k: "X.......X.X.....|X.......X.X.....", s: "....X.......X...|....X.......X...", h: .quarter, tf: "..m...m...m...m.", x: 0.46, y: 0.66),
                PatternSeed("Nervous Syncopation", "Angular", k: "X..X....X..X....|X..X......X.X...", s: "....X..g....X...|....X..g....X...", h: .eighthAccent, x: 0.62, y: 0.66),
                PatternSeed("High Tom Mantra", "Tom Pattern", k: "X.......X.......|X.......X.......", s: "....X.......X...|....X.......X...", h: .quarter, th: "..m...m...m.....", tm: "......m.......m.", tf: "X.......X.......", x: 0.56, y: 0.64),
                PatternSeed("Ride Bell Tension", "Cold Ride", k: "X.m.....X.m.....|X.m.....X...X...", s: "....X.......X...|....X.......X...", h: .rideBellDrive, x: 0.58, y: 0.70),
                PatternSeed("Darkwave Half-Time", "Half-Time", k: "X.......X..m....|X.........X.....", s: "........X.......|........X.......", h: .eighth, tf: "X.m.X.m.X.m.X.m.", x: 0.44, y: 0.62),
                PatternSeed("Sprinting Eighths", "Fast Punk", k: "X.X.....X.X.....|X.X.....X.X...X.", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.66, y: 0.76),
                PatternSeed("Offbeat Kick Push", "Sync", k: "X.....X...X.....|X.....X...X.m...", s: "....X.......X...|....X.......X...", h: .offbeatOpen, x: 0.54, y: 0.64),
                PatternSeed("Minimal Pedal Chug", "Sparse", k: "X.......X.......|X.....m.X.......", s: "....X.......X...|....X.......X...", h: .pedalChug, x: 0.36, y: 0.56),
                PatternSeed("Linear Wire Break", "Jagged", k: "X..m..m...m.X...|X..m..m...X.....", s: "....X..g....X.g.|....X..g....X...", h: .sixteenthPush, x: 0.68, y: 0.66, ghost: 0.36),
                PatternSeed("Anxious Finale", "Climax", k: "X.m.X.m.X.m.X.m.|X.m.X.m.X.X.X...", s: "....X.......X...|....X.......X...", h: .looseWash, cr: "X...............X...............", x: 0.70, y: 0.78)
            ]

        case .popRock:
            return [
                PatternSeed("Chart Backbeat", "4/4 Clean", k: "X.......X.X.....|X.......X.X.....", s: "....X.......X...|....X.......X...", h: .eighth, x: 0.44, y: 0.64),
                PatternSeed("Verse Restraint", "Tight", k: "X.......X..m....|X.......X.......", s: "....X..g....X...|....X..g....X...", h: .sixteenth, x: 0.42, y: 0.52, ghost: 0.36),
                PatternSeed("Big Radio Chorus", "Anthem", k: "X...m.X.X...m...|X...m.X.X.X.....", s: "....X.......X...|....X.......X...", h: .looseWash, cr: "X...............X...............", x: 0.60, y: 0.80),
                PatternSeed("Four-on-Floor Hook", "Driving", k: "X...X...X...X...|X...X...X...X.m.", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.52, y: 0.72),
                PatternSeed("Pop-Punk Sprint", "Fast 8th", k: "X.X.....X.X.....|X.X...m.X.X.....", s: "....X.......X...|....X.......X...", h: .looseWash, x: 0.66, y: 0.82),
                PatternSeed("Syncopated Bounce", "Modern Pop", k: "X..m..X...X.....|X..m..X...X...m.", s: "....X..g....X...|....X..g....X...", h: .sixteenthPush, x: 0.58, y: 0.64, ghost: 0.38),
                PatternSeed("Half-Time Power Ballad", "Half-Time", k: "X.......m...X...|X.......m.......", s: "........X.......|........X.......", h: .eighth, cr: "X...............................", x: 0.40, y: 0.68),
                PatternSeed("Pre-Chorus Tom Pulse", "Build", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X.......X...", h: .floorTomDrive, tf: "X.m.X.m.X.m.X.m.|X.m.X.m.X.m.X.m.", x: 0.54, y: 0.70),
                PatternSeed("Acoustic Ride Groove", "Warm Ride", k: "X.....m.X.......|X.....m.X..m....", s: "....X..g....X.g.|....X..g....X...", h: .rideEighth, x: 0.48, y: 0.58, ghost: 0.44),
                PatternSeed("Offbeat Hat Pop", "Upbeat", k: "X.......X.m.....|X.....m.X.m.....", s: "....X.......X...|....X.......X...", h: .offbeatOpen, x: 0.52, y: 0.64),
                PatternSeed("Swung 90s Pop-Rock", "Swung", k: "X.....m.X.......|X.....m.X...m...", s: "....X..g....X...|....X..g....X...", h: .eighth, x: 0.48, y: 0.62, swing: 0.22),
                PatternSeed("Double-Push Bridge", "Energetic", k: "X.m...X.X.m.....|X.m...X.X.m...X.", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.62, y: 0.74),
                PatternSeed("Crisp 16th Pocket", "Studio", k: "X..m....X..m....|X.....m.X..m....", s: "....X..g...gX...|....X..g...gX.g.", h: .sixteenth, x: 0.56, y: 0.58, ghost: 0.48),
                PatternSeed("Ride Bell Lift", "Bright", k: "X.....X.X.X.....|X.....X.X.X.....", s: "....X.......X...|....X.......X...", h: .rideBellDrive, x: 0.58, y: 0.76),
                PatternSeed("Stadium Encore", "Climax", k: "X.m.X...X.m.X...|X.m.X...X.X.X...", s: "....X.......X...|....X.......X...", h: .looseWash, cr: "X.......X.......X.......X.......", x: 0.68, y: 0.86)
            ]

        case .grunge:
            return [
                PatternSeed("Seattle Slouch", "Laid Back", k: "X.......X.X.....|X.....m.X.......", s: "....X..g....X...|....X..g....X...", h: .looseWash, x: 0.46, y: 0.76, swing: 0.12, ghost: 0.36),
                PatternSeed("Flannel Anthem", "Heavy 8th", k: "X.m...X.X.......|X.m...X.X..m....", s: "....X.......X...|....X.......X...", h: .looseWash, cr: "X...............X...............", x: 0.54, y: 0.82),
                PatternSeed("Tom Verse Rumble", "Tribal Tom", k: "X.......X.......|X.....X.X.......", s: "....X.......X...|....X.......X...", h: .floorTomDrive, tm: "..m.......m.....", tf: "X...X.m.X...X.m.", x: 0.52, y: 0.72),
                PatternSeed("Sludge Half-Time", "Half-Time", k: "X..m....m...X...|X..m....m.......", s: "........X.......|........X..g....", h: .looseWash, x: 0.44, y: 0.80, swing: 0.14),
                PatternSeed("Alt-90s Syncopation", "Sync", k: "X..m..X...m.X...|X..m..X.....m...", s: "....X..g....X.g.|....X..g....X...", h: .eighthAccent, x: 0.60, y: 0.74, ghost: 0.44),
                PatternSeed("Fuzz Punk Thrash", "Fast", k: "X.X.....X.X.....|X.X...X.X.X.....", s: "....X.......X...|....X.......X...", h: .looseWash, x: 0.66, y: 0.86),
                PatternSeed("Quiet-Loud Verse", "Sparse", k: "X.......X.......|X.....m...X.....", s: "....X..g....X...|....X..g....X...", h: .eighth, x: 0.36, y: 0.52, ghost: 0.42),
                PatternSeed("Crash Ride Wash", "Washed", k: "X.....X.X.X.....|X.....X.X.......", s: "....X.......X...|....X.......X...", h: .rideEighth, cr: "X...............X...............", x: 0.56, y: 0.80),
                PatternSeed("Odd-Accent Groove", "Tension", k: "X..X..X...X.....|X..X..X...X.m...", s: "....X.......X...|....X..g....X...", h: .looseWash, x: 0.62, y: 0.76),
                PatternSeed("Heavy Shuffle Drag", "Swung", k: "X.....m.X.m.....|X.....m.X.......", s: "....X..g....X...|....X..g....X...", h: .looseWash, x: 0.50, y: 0.74, swing: 0.30),
                PatternSeed("Double Snare Punch", "Aggressive", k: "X.......X.m.....|X.......X.m.....", s: "....X.......X.X.|....X.......X...", h: .looseWash, x: 0.58, y: 0.82),
                PatternSeed("Floor Tom Stomp", "4/4 Tom", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X.......X...", h: .floorTomDrive, tf: "X.X.X.X.X.X.X.X.|X.X.X.X.X.X.X.X.", x: 0.50, y: 0.78),
                PatternSeed("Slinky Ghost Verse", "Ghosty", k: "X..m....X.....m.|X..m....X.......", s: "....X.g....gX.g.|....X.g....gX...", h: .eighth, x: 0.54, y: 0.60, ghost: 0.56),
                PatternSeed("Big Drop Chorus", "Explosive", k: "X.m.X...X.m.X...|X.m.X...X.X.X...", s: "....X.......X...|....X.......X...", h: .looseWash, cr: "X.......X.......X.......X.......", x: 0.68, y: 0.88),
                PatternSeed("Feedback Outro", "Slow Crash", k: "X.....X...X.....|X.....X...X...X.", s: "....X.......X...|....X.......X...", h: .quarter, cr: "X...X...X...X...|X...X...X...X...", x: 0.48, y: 0.84)
            ]

        case .blackMetal:
            return [
                PatternSeed("Traditional Blast", "16th Blast", k: "X.X.X.X.X.X.X.X.|X.X.X.X.X.X.X.X.", s: ".X.X.X.X.X.X.X.X|.X.X.X.X.X.X.X.X", h: .blastRide, x: 0.80, y: 0.88),
                PatternSeed("Hammer Blast", "Unison Blast", k: "X.X.X.X.X.X.X.X.|X.X.X.X.X.X.X.X.", s: "X.X.X.X.X.X.X.X.|X.X.X.X.X.X.X.X.", h: .blastRide, x: 0.82, y: 0.90),
                PatternSeed("Skank Beat Fury", "Thrash/BM", k: "X...X...X...X...|X...X...X...X...", s: "..X...X...X...X.|..X...X...X...X.", h: .looseWash, x: 0.70, y: 0.86),
                PatternSeed("Blackened D-Beat", "D-Beat", k: "X..XX...X..XX...|X..XX...X..XX...", s: "..X...X...X...X.|..X...X...X...X.", h: .looseWash, x: 0.72, y: 0.88),
                PatternSeed("Tremolo Double-Bass", "16th Kick", k: "X.X.X.X.X.X.X.X.|X.X.X.X.X.X.X.X.", s: "....X.......X...|....X.......X...", h: .rideEighth, x: 0.68, y: 0.84),
                PatternSeed("Half-Time Frost", "Doom BM", k: "X.X.X.X.X.X.X.X.|X.X.X.X.X.X.X.X.", s: "........X.......|........X.......", h: .rideBellDrive, cr: "X...............X...............", x: 0.62, y: 0.82),
                PatternSeed("Norwegian Mid-Tempo", "Cold 4/4", k: "X.m.....X.X.....|X.m.....X.X...X.", s: "....X.......X...|....X.......X...", h: .rideEighth, x: 0.54, y: 0.80),
                PatternSeed("War March Toms", "Tribal BM", k: "X.X.X.X.X.X.X.X.|X.X.X.X.X.X.X.X.", s: "....X.......X...|....X.......X...", h: .floorTomDrive, tf: "X.m.X.m.X.m.X.m.|X.m.X.m.X.m.X.m.", x: 0.64, y: 0.84),
                PatternSeed("Galloping Blizzard", "Gallop", k: "X.XX..X.XX..X.XX|X.XX..X.XX..X.XX", s: "....X.......X...|....X.......X...", h: .rideBellDrive, x: 0.74, y: 0.86),
                PatternSeed("Atmospheric Wash", "Hypnotic", k: "X..mX..mX..mX..m|X..mX..mX..mX..m", s: "........X.......|........X.......", h: .rideEighth, x: 0.58, y: 0.76),
                PatternSeed("Bomb Blast Surge", "Double-Kick", k: "X.X.X.X.X.X.X.X.|X.X.X.X.X.X.X.X.", s: "..X...X...X...X.|..X...X...X...X.", h: .blastRide, cr: "X.......X.......X.......X.......", x: 0.78, y: 0.90),
                PatternSeed("Dark Forest Ritual", "Slow Tom", k: "X.......X.X.....|X.......X.X.....", s: "........X.......|........X.......", h: .quarter, tm: "....m.......m...", tf: "X.......X.......", x: 0.44, y: 0.76),
                PatternSeed("Syncopated Kvlt Riff", "Sync Metal", k: "X.X...X.X...X.X.|X.X...X.X.X.X...", s: "....X.......X...|....X.......X...", h: .looseWash, x: 0.68, y: 0.84),
                PatternSeed("Ride Bell Maelstrom", "Fast Ride", k: "X.X.X.m.X.X.X.m.|X.X.X.m.X.X.X.X.", s: "..X...X...X...X.|..X...X...X...X.", h: .rideBellDrive, x: 0.76, y: 0.88),
                PatternSeed("Apocalypse Breakdown", "Crushing", k: "X.X.....X.X.....|X.X...X.X.X.....", s: "........X.......|........X.......", h: .quarter, cr: "X...X...X...X...|X...X...X...X...", x: 0.60, y: 0.92)
            ]

        case .gothicMetal:
            return [
                PatternSeed("Cathedral March", "Slow Heavy", k: "X.......X.X.....|X.......X.X.....", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.44, y: 0.76),
                PatternSeed("Velvet Doom", "Half-Time", k: "X.....X...X.....|X.....X.........", s: "........X.......|........X.......", h: .rideEighth, cr: "X...............................", x: 0.42, y: 0.78),
                PatternSeed("Symphonic Gallop", "Gallop", k: "X.XX....X.XX....|X.XX....X.XX..X.", s: "....X.......X...|....X.......X...", h: .rideBellDrive, x: 0.64, y: 0.82),
                PatternSeed("Double-Kick Choir", "16th Swell", k: "X.X.X.m.X.X.X.m.|X.X.X.m.X.X.X.X.", s: "....X.......X...|....X.......X...", h: .looseWash, cr: "X...............X...............", x: 0.68, y: 0.86),
                PatternSeed("Nocturne Verse", "Dark Groove", k: "X.......X..m....|X.....m.X.......", s: "....X..g....X...|....X..g....X...", h: .eighth, x: 0.44, y: 0.64, ghost: 0.30),
                PatternSeed("Floor Tom Crypt", "Tom Groove", k: "X.......X.m.....|X.......X.m.....", s: "....X.......X...|....X.......X...", h: .floorTomDrive, tf: "X.m.X.m.X.m.X.m.|X.m.X.m.X.m.X.m.", x: 0.50, y: 0.74),
                PatternSeed("Darkwave Metal", "4/4 Pulse", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X.......X...", h: .sixteenth, x: 0.52, y: 0.76),
                PatternSeed("Bell Tower Chorus", "Ride Bell", k: "X.m...X.X.m.....|X.m...X.X.X.....", s: "....X.......X...|....X.......X...", h: .rideBellDrive, cr: "X...............X...............", x: 0.60, y: 0.84),
                PatternSeed("Wailing Bridge", "Dramatic", k: "X...X.X.X.......|X...X.X.X...X...", s: "....X.......X...|....X.......X...", h: .looseWash, tm: "............m.m.", x: 0.56, y: 0.78),
                PatternSeed("Shadow Waltz-4", "Swung Dark", k: "X.....m.X.......|X.....m.X..m....", s: "....X.......X...|....X.......X...", h: .rideEighth, x: 0.46, y: 0.72, swing: 0.28),
                PatternSeed("Obsidian Breakdown", "Heavy Sync", k: "X.X...X...X.X...|X.X...X.....X...", s: "........X.......|........X.......", h: .quarter, cr: "X...X...X...X...|X...X...X...X...", x: 0.58, y: 0.88),
                PatternSeed("Crimson Drive", "Mid-Fast", k: "X.m.X...X.m.X...|X.m.X...X.m.X.m.", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.64, y: 0.80),
                PatternSeed("Tom Procession", "Orchestral", k: "X.......X.......|X...m...X.......", s: "....X.......X...|....X.......X...", h: .quarter, th: "..m.............", tm: "......m.......m.", tf: "X.......X.......", x: 0.54, y: 0.74),
                PatternSeed("Moonlit Interlude", "Sparse", k: "X.........X.....|X...............", s: "....X.......X...|....X.......X..g", h: .pedalChug, x: 0.34, y: 0.56),
                PatternSeed("Requiem Finale", "Epic", k: "X.X.X...X.X.X...|X.X.X...X.X.X.X.", s: "....X.......X...|....X.......X...", h: .looseWash, cr: "X.......X.......X.......X.......", x: 0.72, y: 0.90)
            ]

        case .synthpop:
            return [
                PatternSeed("80s Linn Classic", "4/4 Retro", k: "X.......X.X.....|X.......X.X.....", s: "....X.......X...|....X.......X...", h: .eighth, x: 0.44, y: 0.64),
                PatternSeed("Neon Four-on-Floor", "Dance Synth", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X.......X...", h: .offbeatOpen, x: 0.50, y: 0.70),
                PatternSeed("Italo Disco Pulse", "Disco 16th", k: "X...X...X...X...|X...X..mX...X...", s: "....X.......X...|....X.......X...", h: .sixteenthPush, x: 0.58, y: 0.68),
                PatternSeed("Gated Ballad", "Half-Time", k: "X.....m...X.....|X.....m.........", s: "........X.......|........X.......", h: .eighth, x: 0.36, y: 0.62),
                PatternSeed("New Wave Sync", "Syncopated", k: "X..m..X...X.....|X..m..X.....m...", s: "....X.......X...|....X.......X...", h: .sixteenth, x: 0.56, y: 0.64),
                PatternSeed("Dark Synth Drive", "Cold 8th", k: "X...X...X.m.X...|X...X...X...X.m.", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.54, y: 0.68),
                PatternSeed("Nu-Disco Velvet", "Swung 16th", k: "X...X...X...X...|X..mX...X...X...", s: "....X..g....X...|....X..g....X...", h: .discoBark, x: 0.60, y: 0.66, swing: 0.18, ghost: 0.30),
                PatternSeed("Arpeggio Lock", "16th Hat", k: "X.....X.X.....X.|X.....X.X.......", s: "....X.......X...|....X.......X...", h: .sixteenth, x: 0.58, y: 0.62),
                PatternSeed("Simmons Tom Hook", "80s Toms", k: "X.......X.X.....|X.......X.......", s: "....X.......X...|....X.......X...", h: .eighth, th: "............X...", tm: ".............X..", tf: "..............X.", x: 0.56, y: 0.68),
                PatternSeed("Electro Funk 84", "Sync Funk", k: "X..m....X..m..X.|X..m....X.....m.", s: "....X..g....X...|....X..g....X..g", h: .sixteenthPush, x: 0.64, y: 0.66, swing: 0.14, ghost: 0.36),
                PatternSeed("Minimal Verse Pulse", "Sparse", k: "X.......X.......|X.........X.....", s: "....X.......X...|....X.......X...", h: .quarter, x: 0.30, y: 0.54),
                PatternSeed("Retrowave Highway", "Driving", k: "X.m...X.X.m...X.|X.m...X.X.m.....", s: "....X.......X...|....X.......X...", h: .sixteenth, x: 0.62, y: 0.72),
                PatternSeed("Offbeat Synth Hook", "Bounce", k: "X.....X...X...m.|X.....X...X.....", s: "....X.......X...|....X.......X...", h: .offbeatOpen, x: 0.56, y: 0.66),
                PatternSeed("Dream Electropop", "Soft 16th", k: "X.......X..m....|X.....m...X.....", s: "....X..g....X...|....X..g....X...", h: .sixteenth, x: 0.46, y: 0.52, ghost: 0.32),
                PatternSeed("Midnight Chorus", "Full Lift", k: "X...X.m.X...X...|X...X.m.X.X.X...", s: "....X.......X...|....X.......X...", h: .offbeatOpen, cr: "X...............X...............", x: 0.66, y: 0.76)
            ]

        case .industrial:
            return [
                PatternSeed("Foundry Stomp", "4/4 Machine", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.52, y: 0.86),
                PatternSeed("EBM Warehouse", "EBM 16th", k: "X...X...X..mX...|X...X...X...X.m.", s: "....X.......X...|....X.......X...", h: .sixteenthPush, x: 0.60, y: 0.86),
                PatternSeed("Hydraulic Piston", "Mechanical", k: "X.X...X.X.X...X.|X.X...X.X.X.....", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.64, y: 0.88),
                PatternSeed("Broken Machine", "Sync Break", k: "X..X..m...X.X...|X..X..m.....X...", s: "....X..g....X.g.|....X..g....X...", h: .sixteenthPush, x: 0.68, y: 0.82, ghost: 0.42),
                PatternSeed("Industrial Metal Riff", "Heavy 16th", k: "X.X.X.m.X.X.X.m.|X.X.X.m.X.X.X.X.", s: "....X.......X...|....X.......X...", h: .looseWash, x: 0.72, y: 0.90),
                PatternSeed("Half-Time Crusher", "Half-Time", k: "X..mX...m...X...|X..mX...m.......", s: "........X.......|........X.......", h: .eighthAccent, tf: "X...X...X...X...", x: 0.54, y: 0.88),
                PatternSeed("Steel Floor Toms", "Tribal Mach", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X.......X...", h: .floorTomDrive, tf: "X.X.X.X.X.X.X.X.|X.X.X.X.X.X.X.X.", x: 0.58, y: 0.84),
                PatternSeed("Cyberpunk Chase", "Fast 16th", k: "X..mX..mX..mX..m|X..mX..mX.X.X...", s: "....X.......X...|....X.......X...", h: .sixteenth, x: 0.70, y: 0.84),
                PatternSeed("Cold Factory Verse", "Minimal", k: "X.......X.m.....|X.......X.......", s: "....X.......X...|....X.......X...", h: .pedalChug, x: 0.38, y: 0.74),
                PatternSeed("Rusted Swing", "Swung Grind", k: "X.....X.X.......|X.....X.X..m....", s: "....X..g....X...|....X..g....X...", h: .looseWash, x: 0.54, y: 0.82, swing: 0.24),
                PatternSeed("Glitch Snare Run", "Dense Ghost", k: "X..m....X.X.....|X..m....X..m....", s: "....X.g.g..gX.g.|....X.g....gX.X.", h: .sixteenthPush, x: 0.72, y: 0.78, ghost: 0.58),
                PatternSeed("Aggrotech Hammer", "4/4 Harsh", k: "X...X...X...X...|X...X.m.X...X.m.", s: "....X.......X...|....X.......X...", h: .offbeatOpen, cr: "X...............X...............", x: 0.62, y: 0.90),
                PatternSeed("Metallic Ride Ping", "Cold Ride", k: "X.m...X.X.......|X.m...X.X.X.....", s: "....X.......X...|....X.......X...", h: .rideBellDrive, x: 0.60, y: 0.84),
                PatternSeed("Syncopated Anvil", "Off-Grid", k: "X..X..X...X..X..|X..X..X...X.....", s: "....X.......X...|....X.......X...", h: .eighthAccent, x: 0.66, y: 0.86),
                PatternSeed("Overdrive Lockdown", "Climax", k: "X.X.X...X.X.X...|X.X.X...X.X.X.X.", s: "....X.......X...|....X.......X...", h: .looseWash, cr: "X.......X.......X.......X.......", x: 0.76, y: 0.92)
            ]

        case .edm:
            return [
                PatternSeed("Mainstage Four", "House 4/4", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X.......X...", h: .offbeatOpen, x: 0.50, y: 0.82),
                PatternSeed("Deep House Groove", "Swung House", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X.......X...", h: .sixteenthPush, x: 0.54, y: 0.74, swing: 0.20),
                PatternSeed("Tech House Roll", "Rolling", k: "X...X...X...X...|X...X..mX...X...", s: "....X..g....X...|....X..g....X...", h: .sixteenthPush, x: 0.62, y: 0.78, swing: 0.16, ghost: 0.34),
                PatternSeed("UK Garage 2-Step", "2-Step", k: "X.........X.....|X......m..X.....", s: "....X.......X...|....X.......X..g", h: .sixteenthPush, x: 0.66, y: 0.74, swing: 0.34, ghost: 0.44),
                PatternSeed("Future Bass Drop", "Halftime", k: "X.....m...X.....|X.......m...X...", s: "........X.......|........X.......", h: .trapRolls, x: 0.60, y: 0.86),
                PatternSeed("Breakbeat Rush", "Breaks", k: "X.....X...X.....|X.....X...X...m.", s: "....X..g....X.g.|....X..g....X...", h: .sixteenth, x: 0.68, y: 0.78, ghost: 0.48),
                PatternSeed("Progressive Build", "Club Drive", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X.......X...", h: .sixteenth, cr: "X...............X...............", x: 0.58, y: 0.80),
                PatternSeed("Melodic Techno", "Hypnotic", k: "X...X...X...X...|X...X...X...X...", s: "....m.......m...|....m.......m...", h: .sixteenthPush, tf: "..m...m...m...m.", x: 0.56, y: 0.76),
                PatternSeed("Trap-EDM Halftime", "Trap Rolls", k: "X..m......X..m..|X.....m...X.....", s: "........X.......|........X.......", h: .trapRolls, x: 0.66, y: 0.84),
                PatternSeed("Electro House Stomp", "Heavy 4/4", k: "X...X...X...X...|X...X...X..mX...", s: "....X.......X...|....X.......X...", h: .offbeatOpen, cr: "X...............X...............", x: 0.58, y: 0.88),
                PatternSeed("Minimal Club Verse", "Stripped", k: "X...X...X...X...|X...X...X...X...", s: "................|................", h: .offbeatOpen, x: 0.34, y: 0.72),
                PatternSeed("Drumstep Slam", "Half-Time", k: "X.........X.....|X.....X.........", s: "........X.......|........X.......", h: .eighthAccent, cr: "X...............X...............", x: 0.54, y: 0.88),
                PatternSeed("Liquid Break", "Fast Sync", k: "X.........X.....|X.........X...m.", s: "....X..g....X.g.|....X..g....X...", h: .sixteenth, x: 0.68, y: 0.74, ghost: 0.50),
                PatternSeed("Festival Snare Lift", "Pre-Drop", k: "X...X...X...X...|X...X...X...X...", s: "X...X...X...X...|X.X.X.X.X.X.X.X.", h: .offbeatOpen, x: 0.74, y: 0.86),
                PatternSeed("Peak-Time Warehouse", "Climax", k: "X...X...X...X...|X...X.m.X...X.m.", s: "....X.......X...|....X.......X...", h: .rideEighth, cr: "X.......X.......X.......X.......", x: 0.72, y: 0.92)
            ]

        case .percussion:
            return [
                PatternSeed("Maqsum Classic", "Middle East", k: "X.....X.........|X.....X.........", s: "..m.....m...X..g|..m.....m...X..g", h: .sixteenth, th: "..X...g...X...g.|..X...g...X...g.", tf: "X.....X.........|X.....X.........", cr: "................................", x: 0.54, y: 0.64, ghost: 0.48),
                PatternSeed("Baladi Groove", "Middle East", k: "X.X.....X.......|X.X.....X.......", s: "....m..g....X.g.|....m..g....X.g.", h: .sixteenth, th: "....X.....m...X.|....X.....m...X.", tf: "X.X.....X.......|X.X.....X.......", cr: "................................", x: 0.56, y: 0.66, ghost: 0.52),
                PatternSeed("Saidi Stride", "Middle East", k: "X.......X.X.....|X.......X.X.....", s: "....X..g....X.g.|....X..g....X.g.", h: .sixteenth, th: "..g.X..g....X.g.|..g.X..g....X.g.", tf: "X.......X.X.....|X.......X.X.....", cr: "................................", x: 0.58, y: 0.68, ghost: 0.50),
                PatternSeed("Malfuf Sprint", "Middle East", k: "X.....m.X.....m.|X.....m.X.....m.", s: "...X..m....X..m.|...X..m....X..m.", h: .sixteenth, th: "...X..X....X..X.|...X..X....X..X.", tf: "X.......X.......|X.......X.......", cr: "................................", x: 0.62, y: 0.70, ghost: 0.42),
                PatternSeed("Ayub Trance", "Middle East", k: "X.....X.X.....X.|X.....X.X.....X.", s: "....m..g....m..g|....m..g....m..g", h: .pedalChug, tm: "....X.......X...", tf: "X.....X.X.....X.|X.....X.X.....X.", cr: "................................", x: 0.50, y: 0.62, ghost: 0.44),
                PatternSeed("Bodhrán Lilt", "Folk", k: "X.....m.X.......|X.....m.X...m...", s: "....m..g....X.g.|....m..g....X...", h: .floorTomDrive, tm: "..g.X..g..g.X..g|..g.X..g..g.X..g", tf: "X.....X.X.....m.|X.....X.X.......", cr: "................................", x: 0.48, y: 0.58, swing: 0.24, ghost: 0.46),
                PatternSeed("Appalachian Stomp", "Folk", k: "X...X...X...X...|X...X...X...X...", s: "....X.......X...|....X.......X..g", h: .pedalChug, tm: "......m.......m.", tf: "X...X...X...X...|X...X...X...X...", cr: "................................", x: 0.44, y: 0.64, swing: 0.16, ghost: 0.36),
                PatternSeed("Campfire Frame Drum", "Folk", k: "X..m....X..m....|X..m....X.......", s: "....m..g....m..g|....m..g....m...", h: .floorTomDrive, th: "..g...g...g...g.", tm: "....X.......X...", tf: "X..m....X..m....|X..m....X.......", cr: "................................", x: 0.46, y: 0.54, swing: 0.18, ghost: 0.48),
                PatternSeed("Celtic Reel Pulse", "Folk", k: "X.....X...X.....|X.....X...X...m.", s: "....X..g....X.g.|....X..g....X.g.", h: .eighth, th: "..m...m...m...m.", tf: "X.....X...X.....|X.....X...X.....", cr: "................................", x: 0.58, y: 0.62, swing: 0.20, ghost: 0.44),
                PatternSeed("Acoustic Roots Brush", "Folk", k: "X.......X..m....|X.....m.X.......", s: "....m.g.g..gm.g.|....m.g.g..gm...", h: .sixteenth, tm: "......m.......m.", tf: "X.......X.......|X.......X.......", cr: "................................", x: 0.48, y: 0.50, swing: 0.22, ghost: 0.58),
                PatternSeed("Odaiko Thunder", "Asian Taiko", k: "X.......X...X...|X.......X.X.....", s: "....m.......X...|....m.......X...", h: .floorTomDrive, th: "..m.X.m...m.X.m.", tm: "......m.......m.", tf: "X.......X...X...|X.......X.X.....", cr: "X...............................", x: 0.56, y: 0.80, ghost: 0.32),
                PatternSeed("Matsuri Festival", "Asian Taiko", k: "X.m.X...X.m.X...|X.m.X...X.m.X.m.", s: "....X..g....X..g|....X..g....X...", h: .quarter, th: "X.m.X.m.X.m.X.m.|X.m.X.m.X.m.X.m.", tm: "..m...m...m...m.", tf: "X...X...X...X...|X...X...X...X...", cr: "X...............X...............", x: 0.68, y: 0.82, ghost: 0.36),
                PatternSeed("Shime-Daiko Interlock", "Asian Taiko", k: "X.....X.X.......|X.....X.X.....m.", s: "..m.X..g..m.X..g|..m.X..g..m.X...", h: .floorTomDrive, th: "X.g.X.g.X.g.X.g.|X.g.X.g.X.g.X.g.", tm: "....X.......X...", tf: "X.....X.X.......|X.....X.X.......", cr: "................................", x: 0.66, y: 0.74, ghost: 0.44),
                PatternSeed("Zen Temple Pulse", "Asian", k: "X...............|X.......m.......", s: "........m.......|........m.......", h: .quarter, th: "............m...", tm: "......m.........", tf: "X.......X.......|X.......X.......", cr: "X...............................", x: 0.32, y: 0.56, ghost: 0.24),
                PatternSeed("Silk Road Ensemble", "World Perc", k: "X..m..X...X.....|X..m..X...X..m..", s: "....X..g....X.g.|....X..g....X...", h: .sixteenth, th: "..m...m...m...m.", tm: "....m.....m.....", tf: "X.....X...X.....|X.....X...X.....", cr: "X...............................", x: 0.64, y: 0.72, ghost: 0.48)
            ]
        }
    }

    // MARK: - 585 Unique Drummer Pattern Names (39 Drummers x 15 Names)
    private static func drummerUniqueNames(for drummer: DrummerProfile) -> [String] {
        switch drummer.id {
        // ROCK
        case "rock_0": return ["Mercer Pocket", "Stadium Swing", "Backroad Drive", "Big Room Verse", "Open Hat Surge", "Midnight Highway", "Floor Tom Roll", "Heavy Backbeat", "Chrome Ride", "Southern Push", "Chorus Thunder", "Snare Drag", "Wide Horizon", "Encore Stomp", "Velvet Kick"]
        case "rock_1": return ["Brooks Linear", "Tight Ghost 16", "Precision Sync", "Studio Snap", "Double Tap Kick", "Modern Hook", "Clipped Hat", "Sharp Bridge", "Pocket Flip", "Crisp Breakdown", "Drive Shift", "Syncopated Lift", "Clean Cut", "Tight Ride", "Pulse Lock"]
        case "rock_2": return ["Vance Garage", "70s Swagger", "Tape Slop", "Loose Ride Wash", "Raw Floor Groove", "Basement Shuffle", "Amp Fuzz Beat", "Dusty Swing", "Crash Alley", "Wild Turnaround", "Vintage Skip", "Lazy Pocket", "Fuzz Chorus", "Dirty Eighths", "Retro Finale"]

        // HEAVY ROCK
        case "heavyRock_0": return ["Kane Hammer", "Iron Gallop", "Double Kick Pit", "Steel Downbeat", "Riff Lock", "Crusher Verse", "Bell Strike", "Warhead Chorus", "Anvil Half-Time", "Heavy Cascade", "Chrome Thrash", "Piston Groove", "Titan Breakdown", "Full Stack", "Sledgehammer"]
        case "heavyRock_1": return ["Salazar Sludge", "Desert Highway", "Stoner Triplet", "Canyon Rumble", "Fuzz Floor Tom", "Sunburst Drag", "Lava Half-Time", "Dust Devil", "Mirage Groove", "Deep Pocket", "Cactus Swing", "Boulder Roll", "Red Rock Chorus", "Heavy Haze", "Dune Stomp"]
        case "heavyRock_2": return ["Lind Anthem", "Nordic Drive", "Ride Bell Hook", "Guitar Wall", "High-Gain Push", "Tight Double", "Arena Riff", "Power Verse", "Sharp Gallop", "Blaze Chorus", "Stage Light", "Precision Heavy", "Tom Barrage", "Skyline Lift", "Final Roar"]

        // INDIE ROCK
        case "indieRock_0": return ["Everett Wire", "Angular Bounce", "Hat Bark Sprint", "Brooklyn Pulse", "Jagged Kick", "Dancefloor Rock", "Sharp Offbeat", "Tight Revival", "Neon Basement", "Sync Verse", "Nervous Bridge", "Staccato Chorus", "Quick Turn", "Electric Stride", "Afterhours"]
        case "indieRock_1": return ["Cho Tape", "Warm Ghost", "Soft Ride Drift", "Intimate Verse", "Velvet Snare", "Lo-Fi Pocket", "Feather Touch", "Rainy Afternoon", "Subtle Swing", "Analog Shimmer", "Quiet Lift", "Bedroom Ride", "Hushed Groove", "Gentle Push", "Fadeout"]
        case "indieRock_2": return ["Gallagher Tom", "Festival Verse", "Big Sky Chorus", "Floor Tom Pulse", "Wide Crash", "Anthem Build", "Arena Indie", "Echo Groove", "Sunset Drive", "Soaring Hook", "Open Hat Wave", "Rolling Bridge", "Crowd Clap Feel", "Bright Surge", "Encore Bloom"]

        // INDIE POP
        case "indiePop_0": return ["Quinn Bounce", "Crisp Bedroom", "Sweet 16th", "Pastel Pulse", "Clean Hook", "Pocket Pop", "Light Sync", "Tight Verse", "Glossy Hat", "Modern Sway", "Breezy Bridge", "Chorus Pop", "Snap Groove", "Warm Four", "Sugar Lift"]
        case "indiePop_1": return ["Park Shimmer", "Cloud Drift", "Dreamy Pocket", "Soft Ghost", "Floating Beat", "Pastel Ride", "Slow Bloom", "Haze Groove", "Velvet 8th", "Moonbeam", "Subtle Skip", "Airy Chorus", "Weightless", "Lullaby Sync", "Twilight"]
        case "indiePop_2": return ["Morales Disco", "Sunlit Upbeat", "Sparkle Four", "Offbeat Joy", "Dance Verse", "Glitter Hat", "Funky Pop", "Bright Build", "Neon Hook", "Summer Stride", "Snap Chorus", "Velvet Swing", "Upbeat Flip", "Party Pulse", "Starlight"]

        // POST PUNK
        case "postPunk_0": return ["Vermeer Motorik", "Autobahn 78", "Hypnotic 8th", "Kraut Pulse", "Endless Rail", "Minimal Snare", "Gray Horizon", "Forward Lock", "Steady Wire", "Cold Drive", "Trans-Europe", "Clockwork", "Static Groove", "Linear March", "Night Train"]
        case "postPunk_1": return ["Novak Ritual", "Coldwave Tom", "Concrete Room", "Floor Mantra", "Stark Shadow", "Austere Beat", "Bleak Pulse", "Iron Floor", "Echo Chamber", "Dark Geometry", "Sharp Bark", "Ice Verse", "Noir Groove", "Tribal Cold", "Monolith"]
        case "postPunk_2": return ["Cross Wire", "Razor Offbeat", "Jagged Disco", "Nervous Kick", "Tension 16th", "Wireframe", "Staccato Punk", "Sharp Pivot", "Electric Twitch", "Club Basement", "Tense Bridge", "Angular Lift", "Split Beat", "Hyper Drive", "Static Shock"]

        // POP ROCK
        case "popRock_0": return ["Sterling Hook", "Prime Time", "Clean Verse", "Chorus Lift", "Studio Gold", "Radio Pocket", "Tight Push", "Bright Groove", "Modern Anthem", "Polished 16th", "Dynamic Rise", "Smooth Bridge", "Top 40 Drive", "Crisp Finale", "Spotlight"]
        case "popRock_1": return ["Reid Drive", "Power Pop 8th", "Upfront Punch", "Fast Hook", "Guitar Bright", "Snappy Fill", "Kick Pickup", "Energetic Verse", "High Gear", "Pop-Punk Edge", "Driving Bridge", "Big Backbeat", "Rocket Chorus", "Turbo Pop", "Victory"]
        case "popRock_2": return ["Grant Nuance", "Session Ghost", "Tasteful Ride", "Hat Footwork", "Organic Pop", "Warm Studio", "Expressive 16th", "Subtle Pocket", "Dynamic Touch", "Acoustic Lock", "Smooth Swing", "Articulate", "Refined Verse", "Balanced Lift", "Master Take"]

        // GRUNGE
        case "grunge_0": return ["Reed Sludge", "Rainy Seattle", "Heavy Drag", "Sloshy Hat", "Bruised Snare", "Deep Gravity", "Muddy Pocket", "Garage Weight", "Slow Burn", "Thick Groove", "Feedback Verse", "Rusted Chorus", "Raw Stomp", "Dark Flannel", "Undertow"]
        case "grunge_1": return ["Thorne Toms", "90s Storm", "Booming Verse", "Tribal Grunge", "Flam Impact", "Mid-Tom Roll", "Heavy Cascade", "Explosive Lift", "Floor Rumble", "Dynamic Crash", "Wild Bridge", "Pounding Hook", "Swirling Toms", "Peak Fury", "Aftershock"]
        case "grunge_2": return ["Callahan Fuzz", "Raw Punk Drive", "Trashy Wash", "Push Tempo", "Jagged Snare", "Amp Riot", "Fast Sludge", "Scrappy 8th", "Loud Chorus", "Broken Glass", "Thrash Verse", "Riot Turn", "Noisy Groove", "Speed Grunge", "Meltdown"]

        // BLACK METAL
        case "blackMetal_0": return ["Frost Blast", "Glacier Skank", "Icy Ride Ping", "Northern Fury", "Blizzard 16th", "Cold Hammer", "Winter Assault", "Frozen Barrage", "Black Wind", "Razor Blast", "Permafrost", "Nightmare Pace", "Fjord Storm", "Relentless", "Eternal Frost"]
        case "blackMetal_1": return ["Ash Tremolo", "Cavernous Doom", "Double Torrent", "Misty Half-Time", "Atmospheric Roll", "Hollow Crypt", "Hypnotic Kick", "Spectral Wash", "Deep Valley", "Obsidian Wave", "Fading Light", "Ghost Ride", "Vast Horizon", "Lunar Pulse", "Dusk March"]
        case "blackMetal_2": return ["Ravn D-Beat", "Blackened Crust", "Tom Fury", "Razor Crash", "Warpath Beat", "Savage Gallop", "Iron Skank", "Chaos Cascade", "Raw Assault", "Brimstone", "Raging Toms", "Feral Drive", "Scorched Earth", "Storm Front", "Ragnarok"]

        // GOTHIC METAL
        case "gothicMetal_0": return ["Black Cathedral", "Doom Swell", "Monumental", "Velvet Weight", "Double Choir", "Crypt March", "Solemn Crash", "Midnight Bell", "Heavy Mourning", "Gargoyle", "Dark Sanctum", "Slow Thunder", "Stone Arch", "Shadow Swell", "Funeral Epic"]
        case "gothicMetal_1": return ["Thorne Symphony", "Crimson Gallop", "Crystal Bell", "Orchestral Tom", "Soaring Drive", "Operatic Lift", "Silver Ride", "Gothic Rush", "Velvet Fury", "Dramatic Turn", "Grand Chorus", "Nocturne Fast", "Crown Jewel", "Overture", "Crescendo"]
        case "gothicMetal_2": return ["Voss Darkwave", "Hypnotic Goth", "Resonant Floor", "Club Cathedral", "Stark Heavy", "Midnight Pulse", "Velvet Backbeat", "Disciplined", "Shadow Floor", "Neon Crypt", "Cold Chorus", "Dark Groove", "Iron Velvet", "Eclipse", "Afterdark"]

        // SYNTHPOP
        case "synthpop_0": return ["Zara Linn", "1983 Pulse", "Retro Sync", "Chrome Snare", "Analog Hook", "Cassette Drive", "Neon Beat", "Quantized 8th", "Synth Bass Lock", "Arcade Groove", "Laser Chorus", "Vintage Pop", "Digital Tom", "VHS Glide", "Outrun"]
        case "synthpop_1": return ["Onda Velvet", "Nu-Disco 16th", "Sleek Upbeat", "Mirrorball", "Glossy Shuffle", "Funky Synth", "Dancefloor Lift", "Silk Hat", "Nightclub", "Groove Machine", "Smooth Four", "Champagne", "Electric Boogie", "French Touch", "Starlight Club"]
        case "synthpop_2": return ["Laurent Noir", "Dark Electro", "Taut Minimal", "Gated Verse", "Paris Midnight", "Cold Synth", "Sharp Build", "Minimal Hook", "Shadow Pop", "Sleek Pulse", "Ice Chorus", "Subtle 16th", "Nocturnal", "Monochrome", "Velvet Wire"]

        // INDUSTRIAL
        case "industrial_0": return ["K-09 Press", "Steel Piston", "Assembly Line", "Quantized Stomp", "Iron Hammer", "Factory Floor", "Mechanical 16th", "Cold Clank", "Turbine Drive", "Hydraulic", "Metal Crunch", "Zero Drift", "Heavy Press", "Grinder", "Shutdown"]
        case "industrial_1": return ["Ward EBM", "Warehouse 128", "Harsh Four", "Tom Slam", "Cold Club", "Strobe Pulse", "Bunker Beat", "Concrete Floor", "Dark Rave", "Bass Stomp", "Brutal 8th", "Industrial House", "Iron Club", "Aggro Drive", "Blackout"]
        case "industrial_2": return ["Sterling Circuit", "Broken Sync", "Cyber Break", "Glitch Ghost", "Jagged Machine", "Data Corrupt", "Wire Break", "Dense 16th", "Neural Beat", "Tech Grind", "Circuit Bent", "Voltage Drop", "Fractured", "Signal Noise", "System Crash"]

        // EDM
        case "edm_0": return ["Nova Mainstage", "Festival Four", "Crisp Offbeat", "Peak House", "Anthem Build", "Laser Drop", "Club Lock", "Big Room 4/4", "Euphoric Lift", "Hands Up", "Ibiza Pulse", "Sunset House", "Rolling Four", "Mainroom", "Afterglow"]
        case "edm_1": return ["Flux 2-Step", "UKG Shuffle", "Future Break", "Nimble 16th", "Syncopated Club", "Liquid Groove", "Skippy Hat", "Garage Swing", "Modern Break", "Fluid Pocket", "Kinetic Step", "Crisp Ghost", "Bassline 2-Step", "Neon Break", "Hyperflux"]
        case "edm_2": return ["Volt Halftime", "Seismic Drop", "Trap Hat Roll", "Sub Heavy", "Bassline Slam", "Tom Drop", "Cavernous Beat", "Rapid 16th", "Festival Bass", "Dubstep Weight", "Dark Halftime", "Voltage Surge", "Heavy Roll", "Peak Drop", "Shockwave"]

        // PERCUSSION (Middle Eastern, Folk, Asian)
        case "percussion_0": return ["Cairo Maqsum", "Desert Baladi", "Nile Saidi", "Alexandria Malfuf", "Sufi Ayub", "Zaffa Procession", "Darbuka Spark", "Riq Shimmer", "Levant Sync", "Shiftetelli 4", "Khaleeji Sway", "Bazaar Rush", "Amber Doum", "Oasis Trance", "Sahara Finale"]
        case "percussion_1": return ["Highland Bodhrán", "Hearth Stomp", "Timber Frame", "Meadow Lilt", "Celtic Jig-4", "Lantern Brush", "Barnwood Groove", "Fiddle Pocket", "Riverbank Roll", "Acoustic Pulse", "Harvest Clap", "Moorland Tom", "Pinewood Skip", "Fireside Sway", "Folk Finale"]
        default:             return ["Odaiko Dawn", "Kyoto Matsuri", "Shime Interlock", "Bamboo Strike", "Samurai March", "Gamelan Cycle", "Temple Gong", "Koto Pulse", "Cedar Taiko", "Storm Ensemble", "Red Gate Drive", "Mountain Echo", "Paper Lantern", "Imperial Roll", "Taiko Climax"]
        }
    }
}
