import Foundation

/// 10 core base kit parts (Kick, Snare, Open Hi-Hat, Closed Hi-Hat, Hi-Hat Pedal Closed,
/// High Tom, Mid Tom, Low Tom, Crash, Ride Cymbal) plus 5 user-assignable free custom slots.
public enum DrumPartID: String, CaseIterable, Codable, Identifiable {
    case kick
    case snare
    case hatOpen
    case hatClosed
    case hatPedal
    case tomHigh
    case tomMid
    case tomLow
    case crash
    case ride
    case custom1
    case custom2
    case custom3
    case custom4
    case custom5

    public var id: String { rawValue }

    public var partIndex: UInt8 {
        UInt8(Self.allCases.firstIndex(of: self) ?? 0)
    }

    public var isCustom: Bool {
        switch self {
        case .custom1, .custom2, .custom3, .custom4, .custom5:
            return true
        default:
            return false
        }
    }

    public var group: DrumPartGroup {
        switch self {
        case .kick: return .kick
        case .snare: return .snare
        case .hatOpen: return .hatOpen
        case .hatClosed: return .hatClosed
        case .hatPedal: return .hatPedal
        case .tomHigh, .tomMid, .tomLow: return .toms
        case .crash: return .crash
        case .ride: return .ride
        case .custom1: return .custom1
        case .custom2: return .custom2
        case .custom3: return .custom3
        case .custom4: return .custom4
        case .custom5: return .custom5
        }
    }

    public var defaultName: String {
        switch self {
        case .kick: return "Kick"
        case .snare: return "Snare"
        case .hatOpen: return "Open Hi-Hat"
        case .hatClosed: return "Closed Hi-Hat"
        case .hatPedal: return "Hi-Hat Pedal Closed"
        case .tomHigh: return "High Tom"
        case .tomMid: return "Mid Tom"
        case .tomLow: return "Low Tom"
        case .crash: return "Crash"
        case .ride: return "Ride Cymbal"
        case .custom1: return "Custom 1"
        case .custom2: return "Custom 2"
        case .custom3: return "Custom 3"
        case .custom4: return "Custom 4"
        case .custom5: return "Custom 5"
        }
    }

    public var shortLabel: String {
        switch self {
        case .kick: return "KIK"
        case .snare: return "SNR"
        case .hatOpen: return "HHO"
        case .hatClosed: return "HHC"
        case .hatPedal: return "HHP"
        case .tomHigh: return "TMH"
        case .tomMid: return "TMM"
        case .tomLow: return "TML"
        case .crash: return "CRS"
        case .ride: return "RID"
        case .custom1: return "C1"
        case .custom2: return "C2"
        case .custom3: return "C3"
        case .custom4: return "C4"
        case .custom5: return "C5"
        }
    }

    public var defaultGMNote: Int {
        switch self {
        case .kick: return 36       // C1 (C3=60)
        case .snare: return 38      // D1
        case .hatOpen: return 46    // A#1
        case .hatClosed: return 42  // F#1
        case .hatPedal: return 44   // G#1
        case .tomHigh: return 48    // C2
        case .tomMid: return 45     // A1
        case .tomLow: return 41     // F1
        case .crash: return 49      // C#2
        case .ride: return 51       // D#2
        case .custom1: return 39    // D#1 (e.g. Clap)
        case .custom2: return 54    // F#2 (e.g. Tambourine)
        case .custom3: return 56    // G#2 (e.g. Cowbell)
        case .custom4: return 63    // D#3 (e.g. Conga)
        case .custom5: return 70    // A#3 (e.g. Shaker)
        }
    }

    public static var baseParts: [DrumPartID] {
        [.kick, .snare, .hatOpen, .hatClosed, .hatPedal, .tomHigh, .tomMid, .tomLow, .crash, .ride]
    }

    public static var customParts: [DrumPartID] {
        [.custom1, .custom2, .custom3, .custom4, .custom5]
    }
}

/// Kit part mute groups for the main view mute/solo strip and sequencer lanes.
public enum DrumPartGroup: String, CaseIterable, Codable, Identifiable {
    case kick
    case snare
    case hatOpen
    case hatClosed
    case hatPedal
    case toms
    case crash
    case ride
    case custom1
    case custom2
    case custom3
    case custom4
    case custom5

    public var id: String { rawValue }

    public var isCore: Bool {
        switch self {
        case .kick, .snare, .hatOpen, .hatClosed, .hatPedal, .toms, .crash, .ride:
            return true
        default:
            return false
        }
    }

    public var label: String {
        switch self {
        case .kick: return "Kick"
        case .snare: return "Snare"
        case .hatOpen: return "Open Hat"
        case .hatClosed: return "Closed Hat"
        case .hatPedal: return "Pedal Hat"
        case .toms: return "Toms"
        case .crash: return "Crash"
        case .ride: return "Ride"
        case .custom1: return "Custom 1"
        case .custom2: return "Custom 2"
        case .custom3: return "Custom 3"
        case .custom4: return "Custom 4"
        case .custom5: return "Custom 5"
        }
    }

    public var shortLabel: String {
        switch self {
        case .kick: return "KICK"
        case .snare: return "SNARE"
        case .hatOpen: return "OPEN HH"
        case .hatClosed: return "CLSD HH"
        case .hatPedal: return "PDL HH"
        case .toms: return "TOMS"
        case .crash: return "CRASH"
        case .ride: return "RIDE"
        case .custom1: return "C1"
        case .custom2: return "C2"
        case .custom3: return "C3"
        case .custom4: return "C4"
        case .custom5: return "C5"
        }
    }
}

/// Rhythmic role for the 5 user-assignable free custom slots (conga, tambourine, cowbell, clap, shaker, sub-kick, etc.).
public enum CustomPartGrooveMode: String, CaseIterable, Codable, Identifiable {
    case off = "Off"
    case quarter = "1/4 Pulse"
    case eighth = "1/8 Drive"
    case sixteenth = "1/16 Shaker"
    case backbeat = "Backbeat"
    case backbeatPush = "Backbeat + &4"
    case offbeat = "Offbeat"
    case syncopated = "Perc Groove"
    case latinClave = "Latin / Afro"
    case kickLayer = "Kick Layer"
    case snareLayer = "Snare Layer"
    case downbeat = "Bar 1 Hit"
    case everyBar1 = "Every Bar 1"
    case fillAccent = "Fill Accent"

    public var id: String { rawValue }
}

/// Smart routing category recognized ONLY by the 3 Percussion drummers when a custom slot is enabled with groove == .off.
public enum SmartPercussionRole: String, Equatable {
    case lowDrum       // Taiko, Odaiko, Bodhrán, Surdo, Frame low, Doum
    case handDrum      // Darbuka, Doumbek, Conga, Bongo, Djembe, Tabla, Cajon, Shime
    case shimmer       // Shaker, Riq, Tambourine, Cabasa, Maraca, Zill, Chime
    case woodClap      // Clap, Woodblock, Clave, Rim, Hyoshigi, Castanet, Stick
    case gongBell      // Gong, Bell, Cowbell, Agogo, Cymbal, Splash
}

public struct KitPartConfig: Codable, Equatable, Identifiable {
    public var id: DrumPartID { part }
    public var part: DrumPartID
    public var customName: String
    public var midiNote: Int         // 0...127
    public var minVelocity: Int      // 1...127
    public var maxVelocity: Int      // 1...127
    public var volume: Double        // 0.0...2.0 (1.0 = 100%)
    public var enabled: Bool
    public var customGroove: CustomPartGrooveMode

    public var displayName: String {
        let trimmed = customName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? part.defaultName : trimmed
    }

    public var smartPercussionRole: SmartPercussionRole? {
        let lower = displayName.lowercased()
        if lower.contains("shaker") || lower.contains("riq") || lower.contains("tamb") || lower.contains("cabasa") || lower.contains("maraca") || lower.contains("zill") || lower.contains("chime") {
            return .shimmer
        } else if lower.contains("gong") || lower.contains("bell") || lower.contains("agogo") || lower.contains("cymbal") || lower.contains("splash") {
            return .gongBell
        } else if lower.contains("clap") || lower.contains("wood") || lower.contains("clave") || lower.contains("rim") || lower.contains("hyoshigi") || lower.contains("castanet") || lower.contains("stick") {
            return .woodClap
        } else if lower.contains("taiko") || lower.contains("odaiko") || lower.contains("bodhran") || lower.contains("bodhrán") || lower.contains("surdo") || lower.contains("bass") || lower.contains("doum") || lower.contains("low") || lower.contains("frame") {
            return .lowDrum
        } else if lower.contains("darbuka") || lower.contains("doumbek") || lower.contains("conga") || lower.contains("bongo") || lower.contains("djembe") || lower.contains("tabla") || lower.contains("cajon") || lower.contains("shime") || lower.contains("perc") {
            return .handDrum
        }
        return nil
    }

    public init(part: DrumPartID,
                customName: String = "",
                midiNote: Int? = nil,
                minVelocity: Int = 20,
                maxVelocity: Int = 127,
                volume: Double = 1.0,
                enabled: Bool? = nil,
                customGroove: CustomPartGrooveMode = .off) {
        self.part = part
        self.customName = customName.isEmpty ? part.defaultName : customName
        self.midiNote = max(0, min(127, midiNote ?? part.defaultGMNote))
        self.minVelocity = max(1, min(127, minVelocity))
        self.maxVelocity = max(self.minVelocity, min(127, maxVelocity))
        self.volume = max(0.0, min(2.0, volume))
        self.enabled = enabled ?? !part.isCustom
        self.customGroove = customGroove
    }

    /// Maps an engine velocity (1...127) through part volume and [minVelocity, maxVelocity].
    public func mappedVelocity(from rawVelocity: Int) -> UInt8 {
        let scaled = Double(max(1, min(127, rawVelocity))) * volume
        let normalized = max(0.0, min(1.0, scaled / 127.0))
        let lo = Double(min(minVelocity, maxVelocity))
        let hi = Double(max(minVelocity, maxVelocity))
        let out = Int((lo + normalized * (hi - lo)).rounded())
        return UInt8(max(1, min(127, out)))
    }
}

public struct KitMap: Codable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var midiChannel: Int       // 0...15 (0 = MIDI Ch 1)
    public var middleCIsC3: Bool      // true: MIDI 60 = C3 (Logic/OneShot/Cubase), false: C4
    public var parts: [KitPartConfig]

    public init(id: UUID = UUID(),
                name: String,
                midiChannel: Int = 0,
                middleCIsC3: Bool = true,
                parts: [KitPartConfig]) {
        self.id = id
        self.name = name
        self.midiChannel = max(0, min(15, midiChannel))
        self.middleCIsC3 = middleCIsC3
        self.parts = parts
    }

    public func config(for part: DrumPartID) -> KitPartConfig {
        parts.first(where: { $0.part == part }) ?? KitPartConfig(part: part)
    }

    public mutating func updateConfig(_ config: KitPartConfig) {
        if let idx = parts.firstIndex(where: { $0.part == config.part }) {
            parts[idx] = config
        } else {
            parts.append(config)
        }
    }

    public func noteName(for midiNote: Int) -> String {
        let clamped = max(0, min(127, midiNote))
        let names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
        let name = names[clamped % 12]
        let octaveOffset = middleCIsC3 ? -2 : -1
        let octave = (clamped / 12) + octaveOffset
        return "\(name)\(octave)"
    }

    // MARK: - Factory Kit Maps for Klevgrand OneShot

    public static func oneShotDefault() -> KitMap {
        let parts = DrumPartID.allCases.map { part -> KitPartConfig in
            switch part {
            case .hatClosed:
                return KitPartConfig(part: part, minVelocity: 24, maxVelocity: 118, volume: 0.95)
            case .hatOpen:
                return KitPartConfig(part: part, minVelocity: 30, maxVelocity: 114, volume: 0.90)
            case .hatPedal:
                return KitPartConfig(part: part, minVelocity: 24, maxVelocity: 110, volume: 0.90)
            case .crash:
                return KitPartConfig(part: part, minVelocity: 40, maxVelocity: 112, volume: 0.88)
            case .ride:
                return KitPartConfig(part: part, minVelocity: 28, maxVelocity: 116, volume: 0.94)
            case .tomHigh, .tomMid, .tomLow:
                return KitPartConfig(part: part, minVelocity: 26, maxVelocity: 122, volume: 0.98)
            case .kick, .snare:
                return KitPartConfig(part: part, minVelocity: 22, maxVelocity: 127, volume: 1.0)
            default:
                return KitPartConfig(part: part)
            }
        }
        return KitMap(name: "OneShot Acoustic (GM)", midiChannel: 0, middleCIsC3: true, parts: parts)
    }

    public static func oneShotHeavyKit() -> KitMap {
        var map = oneShotDefault()
        map.name = "OneShot Heavy / Metal"
        for idx in map.parts.indices {
            switch map.parts[idx].part {
            case .kick:
                map.parts[idx].minVelocity = 80
                map.parts[idx].maxVelocity = 127
                map.parts[idx].volume = 1.08
            case .snare:
                map.parts[idx].minVelocity = 55
                map.parts[idx].maxVelocity = 127
                map.parts[idx].volume = 1.05
            case .crash:
                map.parts[idx].volume = 0.85
            default:
                break
            }
        }
        return map
    }

    public static func oneShotElectronic() -> KitMap {
        var map = oneShotDefault()
        map.name = "OneShot Electronic / EDM"
        for idx in map.parts.indices {
            switch map.parts[idx].part {
            case .kick:
                map.parts[idx].minVelocity = 85
                map.parts[idx].maxVelocity = 127
                map.parts[idx].volume = 1.08
            case .snare:
                map.parts[idx].minVelocity = 60
                map.parts[idx].maxVelocity = 124
            case .hatClosed, .hatOpen, .hatPedal:
                map.parts[idx].minVelocity = 35
                map.parts[idx].maxVelocity = 110
                map.parts[idx].volume = 0.85
            case .custom1:
                map.parts[idx].customName = "Clap"
                map.parts[idx].midiNote = 39
                map.parts[idx].enabled = true
                map.parts[idx].customGroove = .backbeat
            default:
                break
            }
        }
        return map
    }

    public static func oneShotPercussion() -> KitMap {
        var map = oneShotDefault()
        map.name = "OneShot World Percussion"
        for idx in map.parts.indices {
            switch map.parts[idx].part {
            case .custom1:
                map.parts[idx].customName = "Darbuka / Conga"
                map.parts[idx].midiNote = 63
                map.parts[idx].enabled = true
                map.parts[idx].customGroove = .off // Driven smartly by Percussion drummers
            case .custom2:
                map.parts[idx].customName = "Shaker / Riq"
                map.parts[idx].midiNote = 70
                map.parts[idx].enabled = true
                map.parts[idx].customGroove = .off
            case .custom3:
                map.parts[idx].customName = "Clap / Woodblock"
                map.parts[idx].midiNote = 76
                map.parts[idx].enabled = true
                map.parts[idx].customGroove = .off
            case .custom4:
                map.parts[idx].customName = "Taiko / Bodhrán"
                map.parts[idx].midiNote = 64
                map.parts[idx].enabled = true
                map.parts[idx].customGroove = .off
            case .custom5:
                map.parts[idx].customName = "Gong / Bell"
                map.parts[idx].midiNote = 56
                map.parts[idx].enabled = true
                map.parts[idx].customGroove = .off
            default:
                break
            }
        }
        return map
    }

    public static let factoryKitMaps: [KitMap] = [
        oneShotDefault(),
        oneShotHeavyKit(),
        oneShotElectronic(),
        oneShotPercussion()
    ]
}
