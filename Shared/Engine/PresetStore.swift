import Foundation

/// Local sandbox-safe persistence for User Presets & Kit Maps (Requirement 15).
/// Works cleanly under Sideloadly (both free and paid Apple IDs) without requiring App Group entitlements.
public final class PresetStore {
    public static let shared = PresetStore()

    private let fm = FileManager.default
    private let encoder: JSONEncoder = {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        return enc
    }()
    private let decoder: JSONDecoder = {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return dec
    }()

    private var baseDirectory: URL {
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? fm.temporaryDirectory
        let dir = appSupport.appendingPathComponent("DrumXY", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private var presetsDir: URL {
        let dir = baseDirectory.appendingPathComponent("Presets", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private var kitMapsDir: URL {
        let dir = baseDirectory.appendingPathComponent("KitMaps", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    // MARK: - Overall Presets

    public func loadUserPresets() -> [DrumXYPreset] {
        guard let urls = try? fm.contentsOfDirectory(at: presetsDir, includingPropertiesForKeys: nil) else {
            return []
        }
        var items: [DrumXYPreset] = []
        for url in urls where url.pathExtension == "json" {
            if let data = try? Data(contentsOf: url),
               let preset = try? decoder.decode(DrumXYPreset.self, from: data) {
                items.append(preset)
            }
        }
        return items.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public func saveUserPreset(_ preset: DrumXYPreset) {
        let url = presetsDir.appendingPathComponent("\(preset.id.uuidString).json")
        if let data = try? encoder.encode(preset) {
            try? data.write(to: url, options: .atomic)
        }
    }

    public func deleteUserPreset(id: UUID) {
        let url = presetsDir.appendingPathComponent("\(id.uuidString).json")
        try? fm.removeItem(at: url)
    }

    // MARK: - Kit Maps

    public func loadUserKitMaps() -> [KitMap] {
        guard let urls = try? fm.contentsOfDirectory(at: kitMapsDir, includingPropertiesForKeys: nil) else {
            return []
        }
        var items: [KitMap] = []
        for url in urls where url.pathExtension == "json" {
            if let data = try? Data(contentsOf: url),
               let kit = try? decoder.decode(KitMap.self, from: data) {
                items.append(kit)
            }
        }
        return items.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public func saveUserKitMap(_ kitMap: KitMap) {
        let url = kitMapsDir.appendingPathComponent("\(kitMap.id.uuidString).json")
        if let data = try? encoder.encode(kitMap) {
            try? data.write(to: url, options: .atomic)
        }
    }

    public func deleteUserKitMap(id: UUID) {
        let url = kitMapsDir.appendingPathComponent("\(id.uuidString).json")
        try? fm.removeItem(at: url)
    }

    // MARK: - Factory Overall Presets

    public static let factoryPresets: [DrumXYPreset] = {
        func makePreset(name: String, genre: DrumGenre, drummerIdx: Int, kit: KitMap = KitMap.oneShotDefault()) -> DrumXYPreset {
            let drummers = DrummerCatalog.drummers(for: genre)
            let drummer = drummers[min(drummerIdx, drummers.count - 1)]
            let gPats = PatternLibrary.shared.genrePatterns(for: genre)
            let dPats = PatternLibrary.shared.drummerPatterns(for: drummer.id)

            var slots = PatternSlotState.defaultTwentySlots()
            for i in 0..<slots.count {
                slots[i].genre = genre
                slots[i].drummerId = drummer.id
                let pat = (i % 2 == 0) ? gPats[i % gPats.count] : dPats[i % dPats.count]
                slots[i].patternId = pat.id
                slots[i].macros = pat.defaultMacros
            }
            return DrumXYPreset(
                name: name,
                drummerEnabled: true,
                activeSlotIndex: 1,
                exportBarCount: 4,
                slots: slots,
                song: SongArrangement(),
                kitMap: kit
            )
        }

        return [
            makePreset(name: "Arena Rock Session", genre: .rock, drummerIdx: 0),
            makePreset(name: "Seattle Grunge 94", genre: .grunge, drummerIdx: 0),
            makePreset(name: "Coldwave Post-Punk", genre: .postPunk, drummerIdx: 1),
            makePreset(name: "Black Metal Frost", genre: .blackMetal, drummerIdx: 0),
            makePreset(name: "Cathedral Gothic Metal", genre: .gothicMetal, drummerIdx: 1),
            makePreset(name: "Neon 80s Synthpop", genre: .synthpop, drummerIdx: 0, kit: KitMap.oneShotElectronic()),
            makePreset(name: "Foundry Industrial", genre: .industrial, drummerIdx: 0, kit: KitMap.oneShotElectronic()),
            makePreset(name: "Mainstage EDM", genre: .edm, drummerIdx: 0, kit: KitMap.oneShotElectronic()),
            makePreset(name: "World Percussion Session", genre: .percussion, drummerIdx: 0)
        ]
    }()
}
