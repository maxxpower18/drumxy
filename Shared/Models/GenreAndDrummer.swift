import Foundation

/// All 13 supported genres.
public enum DrumGenre: String, CaseIterable, Codable, Identifiable {
    case rock = "Rock"
    case heavyRock = "Heavy Rock"
    case indieRock = "Indie Rock"
    case indiePop = "Indie Pop"
    case postPunk = "Post Punk"
    case popRock = "Pop Rock"
    case grunge = "Grunge"
    case blackMetal = "Black Metal"
    case gothicMetal = "Gothic Metal"
    case synthpop = "Synthpop"
    case industrial = "Industrial"
    case edm = "EDM"
    case percussion = "Percussion"

    public var id: String { rawValue }

    public var shortTag: String {
        switch self {
        case .rock: return "ROCK"
        case .heavyRock: return "HVY"
        case .indieRock: return "INDIE"
        case .indiePop: return "IPOP"
        case .postPunk: return "PPNK"
        case .popRock: return "POPR"
        case .grunge: return "GRNG"
        case .blackMetal: return "BMET"
        case .gothicMetal: return "GOTH"
        case .synthpop: return "SYNT"
        case .industrial: return "INDU"
        case .edm: return "EDM"
        case .percussion: return "PERC"
        }
    }

    public var defaultBPM: Double {
        switch self {
        case .rock: return 118
        case .heavyRock: return 126
        case .indieRock: return 124
        case .indiePop: return 116
        case .postPunk: return 138
        case .popRock: return 122
        case .grunge: return 104
        case .blackMetal: return 175
        case .gothicMetal: return 110
        case .synthpop: return 120
        case .industrial: return 128
        case .edm: return 126
        case .percussion: return 114
        }
    }

    /// True for genres that naturally lean electronic/tighter humanization.
    public var isElectronicLeaning: Bool {
        switch self {
        case .synthpop, .industrial, .edm:
            return true
        default:
            return false
        }
    }

    public var drummers: [DrummerProfile] {
        DrummerCatalog.drummers(for: self)
    }
}

/// Stylistic bias traits that make each of the 36 drummers feel genuinely distinct.
public struct DrummerTraits: Codable, Equatable {
    public let timingBiasMs: Double       // Negative = pushes beat, positive = lays back
    public let ghostAffinity: Double      // 0..1 natural snare ghosting tendency
    public let hatOpenness: Double        // 0..1 tendency toward loose/half-open/open hats
    public let tomFillBias: Double        // 0..1 preference for tom-heavy fills vs snare/linear
    public let ridePreference: Double     // 0..1 tendency to move to ride/bell at high intensity
    public let doubleKickAffinity: Double // 0..1 tendency for extra kick doubles at higher X
    public let defaultHumanize: Double
    public let defaultSwing: Double
    public let defaultFillAmount: Double
    public let defaultFillComplexity: Double
    public let defaultGhostNotes: Double
    public let defaultX: Double
    public let defaultY: Double
}

public struct DrummerProfile: Codable, Equatable, Identifiable {
    public let id: String           // e.g. "rock_0"
    public let genre: DrumGenre
    public let indexInGenre: Int    // 0, 1, or 2
    public let name: String
    public let roleTitle: String
    public let bio: String
    public let traits: DrummerTraits
}

public enum DrummerCatalog {
    public static let allDrummers: [DrummerProfile] = [
        // 1. ROCK
        DrummerProfile(
            id: "rock_0", genre: .rock, indexInGenre: 0,
            name: "Cole Mercer", roleTitle: "Arena Backbeat",
            bio: "Big behind-the-beat snare pocket with open hi-hat lifts and classic tom turnarounds.",
            traits: DrummerTraits(timingBiasMs: 2.5, ghostAffinity: 0.35, hatOpenness: 0.45, tomFillBias: 0.65, ridePreference: 0.40, doubleKickAffinity: 0.25,
                                  defaultHumanize: 0.38, defaultSwing: 0.08, defaultFillAmount: 0.36, defaultFillComplexity: 0.42, defaultGhostNotes: 0.28, defaultX: 0.48, defaultY: 0.68)
        ),
        DrummerProfile(
            id: "rock_1", genre: .rock, indexInGenre: 1,
            name: "Devon Brooks", roleTitle: "Modern Tight Rock",
            bio: "Punchy syncopated kick work, crisp 16th ghost notes, and tight linear fills.",
            traits: DrummerTraits(timingBiasMs: -1.0, ghostAffinity: 0.62, hatOpenness: 0.30, tomFillBias: 0.45, ridePreference: 0.35, doubleKickAffinity: 0.40,
                                  defaultHumanize: 0.26, defaultSwing: 0.04, defaultFillAmount: 0.42, defaultFillComplexity: 0.56, defaultGhostNotes: 0.48, defaultX: 0.58, defaultY: 0.64)
        ),
        DrummerProfile(
            id: "rock_2", genre: .rock, indexInGenre: 2,
            name: "Tessa Vance", roleTitle: "Vintage Garage",
            bio: "Loose 70s swagger with swung eighths, dynamic ride wash, and raw floor-tom rolls.",
            traits: DrummerTraits(timingBiasMs: 3.5, ghostAffinity: 0.48, hatOpenness: 0.60, tomFillBias: 0.72, ridePreference: 0.55, doubleKickAffinity: 0.15,
                                  defaultHumanize: 0.52, defaultSwing: 0.24, defaultFillAmount: 0.44, defaultFillComplexity: 0.46, defaultGhostNotes: 0.36, defaultX: 0.52, defaultY: 0.62)
        ),

        // 2. HEAVY ROCK
        DrummerProfile(
            id: "heavyRock_0", genre: .heavyRock, indexInGenre: 0,
            name: "Viktor Kane", roleTitle: "Riff Hammer",
            bio: "Heavy double-kick punctuations, authoritative crash downbeats, and thunderous fills.",
            traits: DrummerTraits(timingBiasMs: -0.5, ghostAffinity: 0.22, hatOpenness: 0.65, tomFillBias: 0.78, ridePreference: 0.52, doubleKickAffinity: 0.72,
                                  defaultHumanize: 0.28, defaultSwing: 0.02, defaultFillAmount: 0.48, defaultFillComplexity: 0.58, defaultGhostNotes: 0.18, defaultX: 0.56, defaultY: 0.80)
        ),
        DrummerProfile(
            id: "heavyRock_1", genre: .heavyRock, indexInGenre: 1,
            name: "Rico Salazar", roleTitle: "Stoner Groove",
            bio: "Thick laid-back desert weight, swung triplet fills, and booming floor-tom grooves.",
            traits: DrummerTraits(timingBiasMs: 4.5, ghostAffinity: 0.42, hatOpenness: 0.70, tomFillBias: 0.82, ridePreference: 0.60, doubleKickAffinity: 0.35,
                                  defaultHumanize: 0.48, defaultSwing: 0.28, defaultFillAmount: 0.50, defaultFillComplexity: 0.52, defaultGhostNotes: 0.34, defaultX: 0.50, defaultY: 0.76)
        ),
        DrummerProfile(
            id: "heavyRock_2", genre: .heavyRock, indexInGenre: 2,
            name: "Maren Lind", roleTitle: "Anthem Drive",
            bio: "Relentless driving 8th hats and ride bell hooks built for towering guitar choruses.",
            traits: DrummerTraits(timingBiasMs: -1.5, ghostAffinity: 0.30, hatOpenness: 0.55, tomFillBias: 0.68, ridePreference: 0.68, doubleKickAffinity: 0.55,
                                  defaultHumanize: 0.24, defaultSwing: 0.0, defaultFillAmount: 0.44, defaultFillComplexity: 0.54, defaultGhostNotes: 0.24, defaultX: 0.54, defaultY: 0.78)
        ),

        // 3. INDIE ROCK
        DrummerProfile(
            id: "indieRock_0", genre: .indieRock, indexInGenre: 0,
            name: "Jules Everett", roleTitle: "Angular Revival",
            bio: "Busy syncopated kicks, snappy hi-hat barks, and tense danceable rock rhythms.",
            traits: DrummerTraits(timingBiasMs: -1.8, ghostAffinity: 0.55, hatOpenness: 0.40, tomFillBias: 0.42, ridePreference: 0.28, doubleKickAffinity: 0.25,
                                  defaultHumanize: 0.34, defaultSwing: 0.06, defaultFillAmount: 0.38, defaultFillComplexity: 0.52, defaultGhostNotes: 0.44, defaultX: 0.60, defaultY: 0.60)
        ),
        DrummerProfile(
            id: "indieRock_1", genre: .indieRock, indexInGenre: 1,
            name: "Nadia Cho", roleTitle: "Tape Pocket",
            bio: "Intimate ghosted snares, understated ride shimmer, and warm off-grid feel.",
            traits: DrummerTraits(timingBiasMs: 2.2, ghostAffinity: 0.70, hatOpenness: 0.35, tomFillBias: 0.35, ridePreference: 0.55, doubleKickAffinity: 0.12,
                                  defaultHumanize: 0.46, defaultSwing: 0.14, defaultFillAmount: 0.26, defaultFillComplexity: 0.36, defaultGhostNotes: 0.56, defaultX: 0.44, defaultY: 0.48)
        ),
        DrummerProfile(
            id: "indieRock_2", genre: .indieRock, indexInGenre: 2,
            name: "Owen Gallagher", roleTitle: "Festival Tom",
            bio: "Tom-heavy verse pulses opening into wide crashing anthemic choruses.",
            traits: DrummerTraits(timingBiasMs: 0.8, ghostAffinity: 0.38, hatOpenness: 0.58, tomFillBias: 0.80, ridePreference: 0.42, doubleKickAffinity: 0.20,
                                  defaultHumanize: 0.36, defaultSwing: 0.05, defaultFillAmount: 0.45, defaultFillComplexity: 0.48, defaultGhostNotes: 0.30, defaultX: 0.52, defaultY: 0.66)
        ),

        // 4. INDIE POP
        DrummerProfile(
            id: "indiePop_0", genre: .indiePop, indexInGenre: 0,
            name: "Clara Quinn", roleTitle: "Bedroom Bounce",
            bio: "Crisp 16th hi-hats, bouncy syncopated kicks, and tight modern pop hooks.",
            traits: DrummerTraits(timingBiasMs: -0.5, ghostAffinity: 0.46, hatOpenness: 0.28, tomFillBias: 0.32, ridePreference: 0.22, doubleKickAffinity: 0.18,
                                  defaultHumanize: 0.22, defaultSwing: 0.12, defaultFillAmount: 0.30, defaultFillComplexity: 0.40, defaultGhostNotes: 0.36, defaultX: 0.52, defaultY: 0.56)
        ),
        DrummerProfile(
            id: "indiePop_1", genre: .indiePop, indexInGenre: 1,
            name: "Leo Park", roleTitle: "Dream Shimmer",
            bio: "Feathered dynamics, soft ghost textures, and floating mid-tempo grooves.",
            traits: DrummerTraits(timingBiasMs: 1.8, ghostAffinity: 0.60, hatOpenness: 0.32, tomFillBias: 0.38, ridePreference: 0.48, doubleKickAffinity: 0.10,
                                  defaultHumanize: 0.36, defaultSwing: 0.10, defaultFillAmount: 0.24, defaultFillComplexity: 0.34, defaultGhostNotes: 0.48, defaultX: 0.42, defaultY: 0.44)
        ),
        DrummerProfile(
            id: "indiePop_2", genre: .indiePop, indexInGenre: 2,
            name: "Sasha Morales", roleTitle: "Sunlit Disco-Pop",
            bio: "Infectious offbeat hat lifts, tight four-on-the-floor energy, and snappy builds.",
            traits: DrummerTraits(timingBiasMs: -1.2, ghostAffinity: 0.40, hatOpenness: 0.48, tomFillBias: 0.40, ridePreference: 0.25, doubleKickAffinity: 0.20,
                                  defaultHumanize: 0.20, defaultSwing: 0.16, defaultFillAmount: 0.38, defaultFillComplexity: 0.46, defaultGhostNotes: 0.32, defaultX: 0.58, defaultY: 0.62)
        ),

        // 5. POST PUNK
        DrummerProfile(
            id: "postPunk_0", genre: .postPunk, indexInGenre: 0,
            name: "Bram Vermeer", roleTitle: "Motorik Pulse",
            bio: "Hypnotic Kraut-inspired forward drive with disciplined snare and relentless 8ths.",
            traits: DrummerTraits(timingBiasMs: -2.0, ghostAffinity: 0.20, hatOpenness: 0.24, tomFillBias: 0.48, ridePreference: 0.38, doubleKickAffinity: 0.15,
                                  defaultHumanize: 0.18, defaultSwing: 0.0, defaultFillAmount: 0.22, defaultFillComplexity: 0.32, defaultGhostNotes: 0.16, defaultX: 0.50, defaultY: 0.64)
        ),
        DrummerProfile(
            id: "postPunk_1", genre: .postPunk, indexInGenre: 1,
            name: "Kira Novak", roleTitle: "Coldwave Tribal",
            bio: "Stark floor-tom patterns, taut open-hat barks, and austere dark-room geometry.",
            traits: DrummerTraits(timingBiasMs: -0.8, ghostAffinity: 0.26, hatOpenness: 0.42, tomFillBias: 0.85, ridePreference: 0.25, doubleKickAffinity: 0.20,
                                  defaultHumanize: 0.22, defaultSwing: 0.0, defaultFillAmount: 0.34, defaultFillComplexity: 0.44, defaultGhostNotes: 0.20, defaultX: 0.54, defaultY: 0.66)
        ),
        DrummerProfile(
            id: "postPunk_2", genre: .postPunk, indexInGenre: 2,
            name: "Gideon Cross", roleTitle: "Disco-Punk Wire",
            bio: "Razor-sharp offbeat hi-hats, jagged kick displacements, and nervous energy.",
            traits: DrummerTraits(timingBiasMs: -1.6, ghostAffinity: 0.38, hatOpenness: 0.50, tomFillBias: 0.44, ridePreference: 0.30, doubleKickAffinity: 0.22,
                                  defaultHumanize: 0.24, defaultSwing: 0.04, defaultFillAmount: 0.36, defaultFillComplexity: 0.50, defaultGhostNotes: 0.30, defaultX: 0.62, defaultY: 0.68)
        ),

        // 6. POP ROCK
        DrummerProfile(
            id: "popRock_0", genre: .popRock, indexInGenre: 0,
            name: "Hannah Sterling", roleTitle: "Radio Hook",
            bio: "Studio-polished pocket with dynamic verse restraint and explosive chorus lifts.",
            traits: DrummerTraits(timingBiasMs: 0.0, ghostAffinity: 0.44, hatOpenness: 0.38, tomFillBias: 0.50, ridePreference: 0.32, doubleKickAffinity: 0.22,
                                  defaultHumanize: 0.22, defaultSwing: 0.04, defaultFillAmount: 0.38, defaultFillComplexity: 0.46, defaultGhostNotes: 0.32, defaultX: 0.50, defaultY: 0.66)
        ),
        DrummerProfile(
            id: "popRock_1", genre: .popRock, indexInGenre: 1,
            name: "Marcus Reid", roleTitle: "Power Pop Drive",
            bio: "Upfront bright 8th-note momentum, punchy kick pickups, and crisp 2-beat fills.",
            traits: DrummerTraits(timingBiasMs: -1.4, ghostAffinity: 0.32, hatOpenness: 0.46, tomFillBias: 0.56, ridePreference: 0.36, doubleKickAffinity: 0.30,
                                  defaultHumanize: 0.24, defaultSwing: 0.02, defaultFillAmount: 0.44, defaultFillComplexity: 0.52, defaultGhostNotes: 0.24, defaultX: 0.58, defaultY: 0.72)
        ),
        DrummerProfile(
            id: "popRock_2", genre: .popRock, indexInGenre: 2,
            name: "Eliot Grant", roleTitle: "Session Nuance",
            bio: "Expressive snare ghosts, subtle hat footwork, and tasteful ride-to-hat interplay.",
            traits: DrummerTraits(timingBiasMs: 1.2, ghostAffinity: 0.66, hatOpenness: 0.34, tomFillBias: 0.42, ridePreference: 0.52, doubleKickAffinity: 0.16,
                                  defaultHumanize: 0.34, defaultSwing: 0.10, defaultFillAmount: 0.34, defaultFillComplexity: 0.48, defaultGhostNotes: 0.52, defaultX: 0.52, defaultY: 0.56)
        ),

        // 7. GRUNGE
        DrummerProfile(
            id: "grunge_0", genre: .grunge, indexInGenre: 0,
            name: "Dante Reed", roleTitle: "Seattle Sludge",
            bio: "Deep behind-the-beat gravity, sloshy half-open hats, and bruising snare hits.",
            traits: DrummerTraits(timingBiasMs: 4.8, ghostAffinity: 0.42, hatOpenness: 0.78, tomFillBias: 0.72, ridePreference: 0.46, doubleKickAffinity: 0.32,
                                  defaultHumanize: 0.50, defaultSwing: 0.12, defaultFillAmount: 0.46, defaultFillComplexity: 0.50, defaultGhostNotes: 0.36, defaultX: 0.50, defaultY: 0.78)
        ),
        DrummerProfile(
            id: "grunge_1", genre: .grunge, indexInGenre: 1,
            name: "Caleb Thorne", roleTitle: "Alt-90s Tom Storm",
            bio: "Tribal floor-and-mid tom verses colliding into thunderous flammed choruses.",
            traits: DrummerTraits(timingBiasMs: 2.8, ghostAffinity: 0.50, hatOpenness: 0.65, tomFillBias: 0.88, ridePreference: 0.38, doubleKickAffinity: 0.28,
                                  defaultHumanize: 0.44, defaultSwing: 0.08, defaultFillAmount: 0.52, defaultFillComplexity: 0.58, defaultGhostNotes: 0.40, defaultX: 0.56, defaultY: 0.74)
        ),
        DrummerProfile(
            id: "grunge_2", genre: .grunge, indexInGenre: 2,
            name: "Rory Callahan", roleTitle: "Fuzz Punk Raw",
            bio: "Aggressive pushing tempos, wash-heavy cymbals, and jagged snare turnarounds.",
            traits: DrummerTraits(timingBiasMs: -2.2, ghostAffinity: 0.28, hatOpenness: 0.82, tomFillBias: 0.64, ridePreference: 0.40, doubleKickAffinity: 0.42,
                                  defaultHumanize: 0.42, defaultSwing: 0.04, defaultFillAmount: 0.48, defaultFillComplexity: 0.54, defaultGhostNotes: 0.22, defaultX: 0.60, defaultY: 0.84)
        ),

        // 8. BLACK METAL
        DrummerProfile(
            id: "blackMetal_0", genre: .blackMetal, indexInGenre: 0,
            name: "Soren Frost", roleTitle: "Traditional Blast",
            bio: "Relentless 16th blast beats, icy ride pings, and blistering skank-beat transitions.",
            traits: DrummerTraits(timingBiasMs: -1.5, ghostAffinity: 0.15, hatOpenness: 0.60, tomFillBias: 0.74, ridePreference: 0.76, doubleKickAffinity: 0.95,
                                  defaultHumanize: 0.22, defaultSwing: 0.0, defaultFillAmount: 0.48, defaultFillComplexity: 0.72, defaultGhostNotes: 0.12, defaultX: 0.76, defaultY: 0.86)
        ),
        DrummerProfile(
            id: "blackMetal_1", genre: .blackMetal, indexInGenre: 1,
            name: "Valkyr Ash", roleTitle: "Atmospheric Tremolo",
            bio: "Hypnotic double-bass torrents paired with cavernous half-time doom passages.",
            traits: DrummerTraits(timingBiasMs: 1.0, ghostAffinity: 0.22, hatOpenness: 0.68, tomFillBias: 0.78, ridePreference: 0.70, doubleKickAffinity: 0.90,
                                  defaultHumanize: 0.28, defaultSwing: 0.0, defaultFillAmount: 0.42, defaultFillComplexity: 0.62, defaultGhostNotes: 0.18, defaultX: 0.66, defaultY: 0.80)
        ),
        DrummerProfile(
            id: "blackMetal_2", genre: .blackMetal, indexInGenre: 2,
            name: "Henrik Ravn", roleTitle: "Blackened D-Beat",
            bio: "Ferocious crust d-beats, rapid tom cascades, and razor-sharp crash accents.",
            traits: DrummerTraits(timingBiasMs: -2.0, ghostAffinity: 0.18, hatOpenness: 0.74, tomFillBias: 0.82, ridePreference: 0.55, doubleKickAffinity: 0.82,
                                  defaultHumanize: 0.26, defaultSwing: 0.0, defaultFillAmount: 0.54, defaultFillComplexity: 0.68, defaultGhostNotes: 0.14, defaultX: 0.70, defaultY: 0.88)
        ),

        // 9. GOTHIC METAL
        DrummerProfile(
            id: "gothicMetal_0", genre: .gothicMetal, indexInGenre: 0,
            name: "Lucian Black", roleTitle: "Cathedral Doom",
            bio: "Monumental slow-mid weight, sweeping double-kick swells, and dramatic crashes.",
            traits: DrummerTraits(timingBiasMs: 3.0, ghostAffinity: 0.28, hatOpenness: 0.62, tomFillBias: 0.80, ridePreference: 0.64, doubleKickAffinity: 0.68,
                                  defaultHumanize: 0.30, defaultSwing: 0.04, defaultFillAmount: 0.44, defaultFillComplexity: 0.52, defaultGhostNotes: 0.24, defaultX: 0.50, defaultY: 0.78)
        ),
        DrummerProfile(
            id: "gothicMetal_1", genre: .gothicMetal, indexInGenre: 1,
            name: "Evelyn Thorne", roleTitle: "Symphonic Drive",
            bio: "Galloping double kicks, crystalline ride bells, and orchestral tom descents.",
            traits: DrummerTraits(timingBiasMs: -0.6, ghostAffinity: 0.30, hatOpenness: 0.50, tomFillBias: 0.74, ridePreference: 0.72, doubleKickAffinity: 0.78,
                                  defaultHumanize: 0.22, defaultSwing: 0.0, defaultFillAmount: 0.48, defaultFillComplexity: 0.64, defaultGhostNotes: 0.22, defaultX: 0.62, defaultY: 0.80)
        ),
        DrummerProfile(
            id: "gothicMetal_2", genre: .gothicMetal, indexInGenre: 2,
            name: "Damian Voss", roleTitle: "Darkwave Heavy",
            bio: "Hypnotic dark-goth backbeats, resonant floor-tom bridges, and disciplined fills.",
            traits: DrummerTraits(timingBiasMs: 0.5, ghostAffinity: 0.24, hatOpenness: 0.44, tomFillBias: 0.70, ridePreference: 0.48, doubleKickAffinity: 0.48,
                                  defaultHumanize: 0.20, defaultSwing: 0.0, defaultFillAmount: 0.36, defaultFillComplexity: 0.46, defaultGhostNotes: 0.20, defaultX: 0.48, defaultY: 0.72)
        ),

        // 10. SYNTHPOP
        DrummerProfile(
            id: "synthpop_0", genre: .synthpop, indexInGenre: 0,
            name: "Zara K.", roleTitle: "80s Linn Pulse",
            bio: "Machine-tight retro drum-machine precision with iconic syncopated kick hooks.",
            traits: DrummerTraits(timingBiasMs: 0.0, ghostAffinity: 0.25, hatOpenness: 0.22, tomFillBias: 0.58, ridePreference: 0.14, doubleKickAffinity: 0.18,
                                  defaultHumanize: 0.08, defaultSwing: 0.06, defaultFillAmount: 0.34, defaultFillComplexity: 0.42, defaultGhostNotes: 0.18, defaultX: 0.50, defaultY: 0.64)
        ),
        DrummerProfile(
            id: "synthpop_1", genre: .synthpop, indexInGenre: 1,
            name: "Felix Onda", roleTitle: "Nu-Disco Velvet",
            bio: "Glossy 16th hat shuffles, sleek open-hat upbeats, and kinetic dancefloor kicks.",
            traits: DrummerTraits(timingBiasMs: -0.4, ghostAffinity: 0.42, hatOpenness: 0.44, tomFillBias: 0.36, ridePreference: 0.18, doubleKickAffinity: 0.22,
                                  defaultHumanize: 0.12, defaultSwing: 0.18, defaultFillAmount: 0.36, defaultFillComplexity: 0.48, defaultGhostNotes: 0.32, defaultX: 0.60, defaultY: 0.66)
        ),
        DrummerProfile(
            id: "synthpop_2", genre: .synthpop, indexInGenre: 2,
            name: "Mina Laurent", roleTitle: "Dark Electropop",
            bio: "Taut minimal verses, hypnotic gated-feel snares, and crisp electronic builds.",
            traits: DrummerTraits(timingBiasMs: 0.2, ghostAffinity: 0.32, hatOpenness: 0.26, tomFillBias: 0.42, ridePreference: 0.16, doubleKickAffinity: 0.24,
                                  defaultHumanize: 0.10, defaultSwing: 0.04, defaultFillAmount: 0.32, defaultFillComplexity: 0.44, defaultGhostNotes: 0.24, defaultX: 0.46, defaultY: 0.60)
        ),

        // 11. INDUSTRIAL
        DrummerProfile(
            id: "industrial_0", genre: .industrial, indexInGenre: 0,
            name: "K-09 Iron", roleTitle: "Machine Press",
            bio: "Quantized mechanical 16th stomps, ruthless snare slams, and metallic drive.",
            traits: DrummerTraits(timingBiasMs: 0.0, ghostAffinity: 0.28, hatOpenness: 0.36, tomFillBias: 0.62, ridePreference: 0.32, doubleKickAffinity: 0.62,
                                  defaultHumanize: 0.05, defaultSwing: 0.0, defaultFillAmount: 0.40, defaultFillComplexity: 0.56, defaultGhostNotes: 0.22, defaultX: 0.60, defaultY: 0.84)
        ),
        DrummerProfile(
            id: "industrial_1", genre: .industrial, indexInGenre: 1,
            name: "Drexel Ward", roleTitle: "EBM Floor",
            bio: "Pounding four-on-the-floor warehouse pressure, harsh tom stabs, and cold hats.",
            traits: DrummerTraits(timingBiasMs: -0.2, ghostAffinity: 0.20, hatOpenness: 0.42, tomFillBias: 0.68, ridePreference: 0.24, doubleKickAffinity: 0.50,
                                  defaultHumanize: 0.06, defaultSwing: 0.0, defaultFillAmount: 0.38, defaultFillComplexity: 0.50, defaultGhostNotes: 0.16, defaultX: 0.56, defaultY: 0.86)
        ),
        DrummerProfile(
            id: "industrial_2", genre: .industrial, indexInGenre: 2,
            name: "Vex Sterling", roleTitle: "Broken Circuit",
            bio: "Syncopated cyber-rock breaks, dense 16th ghost machinery, and jagged fills.",
            traits: DrummerTraits(timingBiasMs: 0.4, ghostAffinity: 0.56, hatOpenness: 0.48, tomFillBias: 0.54, ridePreference: 0.36, doubleKickAffinity: 0.54,
                                  defaultHumanize: 0.12, defaultSwing: 0.08, defaultFillAmount: 0.46, defaultFillComplexity: 0.66, defaultGhostNotes: 0.46, defaultX: 0.68, defaultY: 0.78)
        ),

        // 12. EDM
        DrummerProfile(
            id: "edm_0", genre: .edm, indexInGenre: 0,
            name: "Nova Pulse", roleTitle: "Mainstage House",
            bio: "Locked four-on-the-floor kick, crisp offbeat open hats, and festival snare rises.",
            traits: DrummerTraits(timingBiasMs: 0.0, ghostAffinity: 0.22, hatOpenness: 0.54, tomFillBias: 0.34, ridePreference: 0.28, doubleKickAffinity: 0.24,
                                  defaultHumanize: 0.04, defaultSwing: 0.10, defaultFillAmount: 0.44, defaultFillComplexity: 0.58, defaultGhostNotes: 0.18, defaultX: 0.54, defaultY: 0.80)
        ),
        DrummerProfile(
            id: "edm_1", genre: .edm, indexInGenre: 1,
            name: "Kaito Flux", roleTitle: "Future Break",
            bio: "Syncopated UKG 2-step & breakbeat pockets with nimble 16th hat articulations.",
            traits: DrummerTraits(timingBiasMs: 0.3, ghostAffinity: 0.58, hatOpenness: 0.38, tomFillBias: 0.40, ridePreference: 0.22, doubleKickAffinity: 0.30,
                                  defaultHumanize: 0.10, defaultSwing: 0.26, defaultFillAmount: 0.42, defaultFillComplexity: 0.62, defaultGhostNotes: 0.48, defaultX: 0.64, defaultY: 0.72)
        ),
        DrummerProfile(
            id: "edm_2", genre: .edm, indexInGenre: 2,
            name: "Aria Volt", roleTitle: "Bass Halftime",
            bio: "Cavernous halftime drops, rapid-fire hat rolls, and seismic tom pickups.",
            traits: DrummerTraits(timingBiasMs: 0.0, ghostAffinity: 0.36, hatOpenness: 0.42, tomFillBias: 0.52, ridePreference: 0.18, doubleKickAffinity: 0.36,
                                  defaultHumanize: 0.06, defaultSwing: 0.08, defaultFillAmount: 0.48, defaultFillComplexity: 0.66, defaultGhostNotes: 0.30, defaultX: 0.62, defaultY: 0.84)
        ),

        // 13. PERCUSSION (Middle Eastern, Folk, Asian)
        DrummerProfile(
            id: "percussion_0", genre: .percussion, indexInGenre: 0,
            name: "Tariq Haddad", roleTitle: "Middle Eastern",
            bio: "Darbuka & riq-inspired Maqsum, Baladi, Saidi, and Malfuf grooves with crisp doum-tek-ka phrasing.",
            traits: DrummerTraits(timingBiasMs: 1.4, ghostAffinity: 0.72, hatOpenness: 0.30, tomFillBias: 0.86, ridePreference: 0.22, doubleKickAffinity: 0.24,
                                  defaultHumanize: 0.40, defaultSwing: 0.10, defaultFillAmount: 0.44, defaultFillComplexity: 0.62, defaultGhostNotes: 0.56, defaultX: 0.60, defaultY: 0.64)
        ),
        DrummerProfile(
            id: "percussion_1", genre: .percussion, indexInGenre: 1,
            name: "Maeve Brennan", roleTitle: "Folk",
            bio: "Bodhrán, frame-drum, and acoustic roots percussion with lilting tom pulses and warm brush-feel dynamics.",
            traits: DrummerTraits(timingBiasMs: 2.6, ghostAffinity: 0.58, hatOpenness: 0.25, tomFillBias: 0.78, ridePreference: 0.30, doubleKickAffinity: 0.14,
                                  defaultHumanize: 0.48, defaultSwing: 0.22, defaultFillAmount: 0.36, defaultFillComplexity: 0.44, defaultGhostNotes: 0.46, defaultX: 0.48, defaultY: 0.56)
        ),
        DrummerProfile(
            id: "percussion_2", genre: .percussion, indexInGenre: 2,
            name: "Kenji Sato", roleTitle: "Asian",
            bio: "Taiko ensemble power and interlocking shime-daiko rolls blending deep odaiko weight with razor-sharp accents.",
            traits: DrummerTraits(timingBiasMs: -0.6, ghostAffinity: 0.46, hatOpenness: 0.38, tomFillBias: 0.92, ridePreference: 0.42, doubleKickAffinity: 0.38,
                                  defaultHumanize: 0.28, defaultSwing: 0.04, defaultFillAmount: 0.50, defaultFillComplexity: 0.64, defaultGhostNotes: 0.36, defaultX: 0.58, defaultY: 0.76)
        ),
    ]

    public static func drummers(for genre: DrumGenre) -> [DrummerProfile] {
        allDrummers.filter { $0.genre == genre }
    }

    public static func drummer(id: String) -> DrummerProfile {
        allDrummers.first(where: { $0.id == id }) ?? allDrummers[0]
    }
}
