import Foundation

/// Essential kit parts plus 5 user-assignable custom slots (Requirement 8).
public enum DrumPartID: String, CaseIterable, Codable, Identifiable {
    case kick
    case snare
    case hatClosed
    case hatTight
    case hatHalfOpen
    case hatPedal
    case hatOpen
    case ride
    case rideBell
    case crash
    case tomHigh
    case tomMid
    case tomFloor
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
        case .hatClosed, .hatTight, .hatHalfOpen, .hatPedal, .hatOpen: return .hats
        case .ride, .rideBell: return .ride
        case .crash: return .crash
        case .tomHigh, .tomMid, .tomFloor: return .toms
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
        case .hatClosed: return "Hat Closed"
        case .hatTight: return "Hat Tight"
        case .hatHalfOpen: return "Hat Half-Open"
        case .hatPedal: return "Hat Pedal"
        case .hatOpen: return "Hat Open"
        case .ride: return "Ride"
        case .rideBell: return "Ride Bell"
        case .crash: return "Crash"
        case .tomHigh: return "High Tom"
        case .tomMid: return "Mid Tom"
        case .tomFloor: return "Floor Tom"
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
        case .hatClosed: return "HHC"
        case .hatTight: return "HHT"
        case .hatHalfOpen: return "HHH"
        case .hatPedal: return "HHP"
        case .hatOpen: return "HHO"
        case .ride: return "RID"
        case .rideBell: return "RBL"
        case .crash: return "CRS"
        case .tomHigh: return "TM1"
        case .tomMid: return "TM2"
        case .tomFloor: return "FLR"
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
        case .hatClosed: return 42  // F#1
        case .hatTight: return 42   // F#1 (remap in Kit Map if OneShot has dedicated tip/tight key)
        case .hatHalfOpen: return 46 // A#1 (remap in Kit Map if OneShot has dedicated half-open key)
        case .hatPedal: return 44   // G#1
        case .hatOpen: return 46    // A#1
        case .ride: return 51       // D#2
        case .rideBell: return 53   // F2
        case .crash: return 49      // C#2
        case .tomHigh: return 48    // C2
        case .tomMid: return 45     // A1
        case .tomFloor: return 41   // F1
        case .custom1: return 39    // D#1 (e.g., Clap / Perc)
        case .custom2: return 54    // F#2 (e.g., Tambourine)
        case .custom3: return 56    // G#2 (e.g., Cowbell)
        case .custom4: return 63    // D#3 (e.g., Conga Hi)
        case .custom5: return 70    // A#3 (e.g., Shaker)
        }
    }
}

/// High-level kit part mute groups (Requirement 6: turn off any drum part cleanly).
public enum DrumPartGroup: String, CaseIterable, Codable, Identifiable {
    case kick
    case snare
    case hats
    case ride
    case crash
    case toms
    case custom1
    case custom2
    case custom3
    case custom4
    case custom5

    public var id: String { rawValue }

    public var isCore: Bool {
        switch self {
        case .kick, .snare, .hats, .ride, .crash, .toms:
            return true
        default:
            return false
        }
    }

    public var label: String {
        switch self {
        case .kick: return "Kick"
        case .snare: return "Snare"
        case .hats: return "Hats"
        case .ride: return "Ride"
        case .crash: return "Crash"
        case .toms: return "Toms"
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
        case .hats: return "HATS"
        case .ride: return "RIDE"
        case .crash: return "CRASH"
        case .toms: return "TOMS"
        case .custom1: return "C1"
        case .custom2: return "C2"
        case .custom3: return "C3"
        case .custom4: return "C4"
        case .custom5: return "C5"
        }
    }
}

/// Rhythmic mode for the 5 user-assignable custom kit slots (e.g. Tambourine, Conga, Cowbell).
public enum CustomPartGrooveMode: String, CaseIterable, Codable, Identifiable {
    case off = "Off"
    case quarter = "1/4 Pulse"
    case eighth = "1/8 Drive"
    case sixteenth = "1/16 Shaker"
    case backbeat = "Backbeat"
    case offbeat = "Offbeat"
    case syncopated = "Perc Groove"
    case downbeat = "Bar 1 Hit"

    public var id: String { rawValue }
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
            case .hatClosed, .hatTight:
                return KitPartConfig(part: part, minVelocity: 24, maxVelocity: 118, volume: 0.95)
            case .hatHalfOpen, .hatOpen:
                return KitPartConfig(part: part, minVelocity: 30, maxVelocity: 115, volume: 0.90)
            case .crash:
                return KitPartConfig(part: part, minVelocity: 40, maxVelocity: 112, volume: 0.88)
            case .kick, .snare:
                return KitPartConfig(part: part, minVelocity: 22, maxVelocity: 127, volume: 1.0)
            default:
                return KitPartConfig(part: part)
            }
        }
        return KitMap(name: "OneShot Acoustic (GM)", midiChannel: 0, middleCIsC3: true, parts: parts)
    }

    public static func oneShotExtendedHats() -> KitMap {
        var map = oneShotDefault()
        map.name = "OneShot Extended Hats"
        var tight = map.config(for: .hatTight)
        tight.midiNote = 22
        map.updateConfig(tight)

        var halfOpen = map.config(for: .hatHalfOpen)
        halfOpen.midiNote = 26
        map.updateConfig(halfOpen)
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
            case .hatClosed, .hatTight, .hatOpen, .hatHalfOpen:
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

    public static let factoryKitMaps: [KitMap] = [
        oneShotDefault(),
        oneShotExtendedHats(),
        oneShotElectronic()
    ]
}
