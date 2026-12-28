import Foundation

/// Writes a clean, DAW-universal Standard MIDI File (SMF Type 0, 480 PPQ)
/// for direct drag-and-drop onto REM DAW's timeline (Requirement 9).
public enum MIDIFileExporter {

    private static let ppq: UInt16 = 480

    public static func makeMIDIFileData(events: [DrumXYMIDIEvent],
                                        totalBeats: Double,
                                        tempoBPM: Double,
                                        trackName: String) -> Data {
        let clampedBPM = max(30.0, min(300.0, tempoBPM))
        let microsecondsPerQuarter = UInt32((60_000_000.0 / clampedBPM).rounded())

        struct RawMIDIAction {
            let tick: UInt64
            let priority: Int // NoteOff (0) before NoteOn (1) at identical tick
            let bytes: [UInt8]
        }

        var actions: [RawMIDIAction] = []
        actions.reserveCapacity(events.count * 2 + 4)

        // Meta: Track Name (FF 03 len text)
        let nameBytes = Array(trackName.prefix(48).utf8)
        var nameMeta: [UInt8] = [0xFF, 0x03]
        nameMeta.append(contentsOf: encodeVLQ(UInt64(nameBytes.count)))
        nameMeta.append(contentsOf: nameBytes)
        actions.append(RawMIDIAction(tick: 0, priority: -3, bytes: nameMeta))

        // Meta: Time Signature 4/4 (FF 58 04 04 02 18 08)
        actions.append(RawMIDIAction(tick: 0, priority: -2, bytes: [0xFF, 0x58, 0x04, 0x04, 0x02, 0x18, 0x08]))

        // Meta: Set Tempo (FF 51 03 tt tt tt)
        let t0 = UInt8((microsecondsPerQuarter >> 16) & 0xFF)
        let t1 = UInt8((microsecondsPerQuarter >> 8) & 0xFF)
        let t2 = UInt8(microsecondsPerQuarter & 0xFF)
        actions.append(RawMIDIAction(tick: 0, priority: -1, bytes: [0xFF, 0x51, 0x03, t0, t1, t2]))

        let endTick = UInt64(max(1.0, (totalBeats * Double(ppq)).rounded()))

        for ev in events {
            guard ev.beatPosition >= 0.0 && ev.beatPosition < totalBeats else { continue }
            let onTick = UInt64((ev.beatPosition * Double(ppq)).rounded())
            let durTicks = max(UInt64(20), UInt64((ev.durationBeats * Double(ppq)).rounded()))
            let offTick = min(endTick, onTick + durTicks)

            let ch = ev.channel & 0x0F
            let note = ev.note & 0x7F
            let vel = max(UInt8(1), min(UInt8(127), ev.velocity))

            actions.append(RawMIDIAction(tick: onTick, priority: 1, bytes: [0x90 | ch, note, vel]))
            actions.append(RawMIDIAction(tick: offTick, priority: 0, bytes: [0x80 | ch, note, 0]))
        }

        actions.sort {
            if $0.tick != $1.tick { return $0.tick < $1.tick }
            return $0.priority < $1.priority
        }

        var trackBody = Data()
        var lastTick: UInt64 = 0

        for act in actions {
            let delta = (act.tick >= lastTick) ? (act.tick - lastTick) : 0
            lastTick = act.tick
            trackBody.append(contentsOf: encodeVLQ(delta))
            trackBody.append(contentsOf: act.bytes)
        }

        // End of Track at exact bar boundary so the DAW clip length is exact (4 bars, 8 bars, or full song)
        let finalDelta = (endTick >= lastTick) ? (endTick - lastTick) : 0
        trackBody.append(contentsOf: encodeVLQ(finalDelta))
        trackBody.append(contentsOf: [0xFF, 0x2F, 0x00])

        var file = Data()
        // MThd header chunk: format 0, 1 track, 480 PPQ
        file.append(contentsOf: [0x4D, 0x54, 0x68, 0x64]) // "MThd"
        file.append(contentsOf: uint32BE(6))
        file.append(contentsOf: uint16BE(0))              // Format 0
        file.append(contentsOf: uint16BE(1))              // 1 track
        file.append(contentsOf: uint16BE(ppq))            // 480 PPQ

        // MTrk track chunk
        file.append(contentsOf: [0x4D, 0x54, 0x72, 0x6B]) // "MTrk"
        file.append(contentsOf: uint32BE(UInt32(trackBody.count)))
        file.append(trackBody)

        return file
    }

    public static func writeTemporaryMIDIFile(data: Data, suggestedFileName: String) -> URL? {
        let sanitized = suggestedFileName
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: " ", with: "_")
        let finalName = sanitized.hasSuffix(".mid") ? sanitized : "\(sanitized).mid"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(finalName)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    private static func encodeVLQ(_ value: UInt64) -> [UInt8] {
        var v = value
        var buffer: [UInt8] = [UInt8(v & 0x7F)]
        v >>= 7
        while v > 0 {
            buffer.append(UInt8((v & 0x7F) | 0x80))
            v >>= 7
        }
        return buffer.reversed()
    }

    private static func uint16BE(_ v: UInt16) -> [UInt8] {
        [UInt8((v >> 8) & 0xFF), UInt8(v & 0xFF)]
    }

    private static func uint32BE(_ v: UInt32) -> [UInt8] {
        [
            UInt8((v >> 24) & 0xFF),
            UInt8((v >> 16) & 0xFF),
            UInt8((v >> 8) & 0xFF),
            UInt8(v & 0xFF)
        ]
    }
}
