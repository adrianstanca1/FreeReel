import Foundation

/// Turns raw narration lines into planned shots: shot type, camera move,
/// a visual prompt (ready for any image/video model the user plugs in),
/// and sound cues — all deterministic and style-aware, no network needed.
enum Production {

    static func plan(_ scenes: [Scene], style: VideoStyle, topic: String) -> [Scene] {
        scenes.enumerated().map { i, s in
            var out = s
            out.shotType = shotType(for: s.narration, style: style, index: i, total: scenes.count)
            out.cameraMove = cameraMove(for: out.shotType, index: i)
            out.visualPrompt = visualPrompt(for: s.narration, style: style, shot: out.shotType, topic: topic)
            out.sfxCues = sfxCues(for: s.narration, style: style, index: i)
            return out
        }
    }

    static func shotType(for line: String, style: VideoStyle, index: Int, total: Int) -> String {
        let l = line.lowercased()
        if containsDigit(l) || l.contains("billion") || l.contains("million") || l.contains("percent") { return "Number hero card" }
        if l.contains("map") || l.contains("empire") || l.contains("front") { return "Map / chart insert" }
        if index == 0 { return "Establishing wide" }
        if index == total - 1 { return "Silhouette tableau" }
        switch style.family {
        case .news: return ["Establishing wide", "Over-shoulder", "Insert: hands/prop", "Close-up reaction"][index % 4]
        case .map: return ["Map / chart insert", "Dive to valley wide", "Territory fill timelapse", "City rise (3D-style)"][index % 4]
        case .numbers: return ["Number hero card", "Medium two-shot", "Insert: hands/prop", "Close-up reaction"][index % 4]
        case .screen: return ["Screen capture beat", "Close-up reaction", "Insert: hands/prop", "Montage beat"][index % 4]
        default: return shotTypes[index % shotTypes.count]
        }
    }

    static func cameraMove(for shot: String, index: Int) -> String {
        switch shot {
        case "Number hero card": return "Snap cut punch-in"
        case "Map / chart insert": return index % 2 == 0 ? "Dive to map" : "Pan left→right"
        case "Establishing wide": return "Rise / crane up"
        case "Close-up reaction": return "Slow push-in"
        case "Silhouette tableau": return "Slow push-in"
        default: return cameraMoves[index % cameraMoves.count]
        }
    }

    static func visualPrompt(for line: String, style: VideoStyle, shot: String, topic: String) -> String {
        let subject = line.count > 90 ? String(line.prefix(90)) + "…" : line
        let look: String
        switch style.family {
        case .numbers: look = "flat vector explainer, bold numbers, clean charts"
        case .news: look = "cinematic 3D reconstruction, realistic light, evidence props"
        case .map: look = "painted relief map, territories in colour, camera dive"
        case .characters: look = "stylized characters acting the line, soft stage light"
        case .blocks: look = "voxel block world, path-traced light, film camera"
        case .ink: look = "wet ink wash on rice paper, red seal accent"
        case .print: look = "black-and-white woodcut print, single red accent"
        case .screen: look = "screen-recorded tape aesthetic, glitch washes, framed UI cards"
        case .graph: look = "graph paper board, glowing marker line drawing itself"
        case .deco: look = "art-deco cut paper, giant type, gold rays"
        case .watercolor: look = "soft watercolor washes on cotton paper, vermilion accent"
        case .pictogram: look = "simple bold pictograms on plain background"
        case .textbook: look = "flat cartoon textbook illustration, labelled diagrams"
        }
        return "\(shot) — \(look). Subject: \(subject) (video about: \(topic))"
    }

    /// Keyword-driven sound cues + a style bed cue per scene.
    static func sfxCues(for line: String, style: VideoStyle, index: Int) -> [String] {
        let l = line.lowercased()
        var cues: [String] = []
        if l.contains("billion") || l.contains("million") || l.contains("$") || l.contains("market") || l.contains("money") { cues += ["cash register ding", "coin cascade", "paper shuffling"] }
        if l.contains("crash") || l.contains("explod") || l.contains("broke") || l.contains("collapse") { cues += ["deep boom", "glass crackle", "rumble swell"] }
        if l.contains("war") || l.contains("army") || l.contains("battle") || l.contains("front") { cues += ["distant artillery", "radio static burst", "boot march"] }
        if l.contains("map") || l.contains("empire") || l.contains("territor") { cues += ["paper whoosh", "soft ink brush"] }
        if l.contains("fight") || l.contains("punch") || l.contains("hit") { cues += ["whoosh-punch", "impact thud"] }
        if l.contains("phone") || l.contains("message") || l.contains("alert") { cues += ["notification ping"] }
        if l.contains("night") || l.contains("dark") || l.contains("horror") || l.contains("rule") { cues += ["tape hiss swell", "low drone pulse"] }
        if cues.isEmpty { cues = ["soft whoosh", "subtle tick (counter)"] }
        cues.append("music: \(musicMood(style: style, index: index))")
        return cues
    }

    static func musicMood(style: VideoStyle, index: Int) -> String {
        switch style.family {
        case .news, .map: return index == 0 ? "tense strings swell" : "low pulse bed"
        case .print, .ink: return "sparse solo instrument"
        case .screen: return "VHS-era synth pad"
        case .watercolor, .deco: return "warm nostalgic keys"
        default: return "playful pizzicato groove"
        }
    }

    private static func containsDigit(_ s: String) -> Bool { s.contains(where: { $0.isNumber }) }
}

/// Generates an original, royalty-free music bed as a 16-bit PCM WAV:
/// a gentle chord arpeggio (Am–F–C–G) synthesized from sine waves —
/// no samples, no licences, works offline. Version 1 is an instrumental
/// bed under the narration; per-scene SFX placement is listed in the
/// Editor for the render roadmap.
enum MusicBed {
    static func generate(seconds: Double, title: String) throws -> URL {
        let sr = 44100
        let total = Int(seconds) * sr
        let chords: [[Double]] = [[220.0, 261.63, 329.63],   // Am
                                  [174.61, 220.0, 261.63],   // F
                                  [196.0, 246.94, 293.66],   // G (lift)
                                  [261.63, 329.63, 392.0]]   // C
        var pcm = Data(capacity: total * 2)
        let beat = Double(sr) / 2.0 // 120bpm eighth-note arpeggio grid
        for n in 0..<total {
            let t = Double(n) / Double(sr)
            let bar = Int(t / 2.0); let chord = chords[bar % chords.count]
            let step = Int(t * 2.0) % 3
            let freq = chord[step]
            let env = 0.5 + 0.5 * sin(2 * .pi * (t.truncatingRemainder(dividingBy: 0.5)) / 0.5)
            let swell = min(1.0, t / 2.0) * min(1.0, max(0.0, (seconds - t)) / 2.0 + 0.15)
            var v = sin(2 * .pi * freq * t) * 0.22 * env
            v += sin(2 * .pi * freq * 2 * t) * 0.05 * env
            v += sin(2 * .pi * chord[(step + 1) % 3] * t) * 0.07 * env
            _ = beat
            let sample = Int16(max(-1, min(1, v * swell)) * 0.8 * Double(Int16.max))
            pcm.append(contentsOf: [UInt8(sample & 0xff), UInt8((sample >> 8) & 0xff)])
        }
        // WAV (PCM16 mono) header
        var wav = Data()
        func tag(_ s: String) { wav.append(contentsOf: Array(s.utf8)) }
        func u32(_ v: UInt32) { wav.append(contentsOf: withUnsafeBytes(of: v.littleEndian) { Array($0) }) }
        func u16(_ v: UInt16) { wav.append(contentsOf: withUnsafeBytes(of: v.littleEndian) { Array($0) }) }
        tag("RIFF"); u32(UInt32(36 + pcm.count)); tag("WAVE"); tag("fmt ")
        u32(16); u16(1); u16(1); u32(UInt32(sr)); u32(UInt32(sr * 2)); u16(2); u16(16)
        tag("data"); u32(UInt32(pcm.count)); wav.append(pcm)

        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Exports", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safe = title.replacingOccurrences(of: "[^A-Za-z0-9 -]", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces).prefix(30)
        let url = dir.appendingPathComponent("\(safe.isEmpty ? "freereel" : safe)-bed.wav")
        try wav.write(to: url)
        return url
    }
}

/// Synthesized preview sounds for per-scene SFX cues (whoosh, tick, pop,
/// ding, riser…). Deterministic-ish PCM generated in code — no samples —
/// cached as small WAVs in Documents/Exports. Preview in the Editor; the
/// final mux currently beds music+voice (cue placement in exports is next).
enum SFXSynth {
    static func url(for cue: String) throws -> URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Exports", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safe = cue.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }.joined(separator: "-")
        let url = dir.appendingPathComponent("sfx-\(safe.isEmpty ? "blip" : String(safe.prefix(30))).wav")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        try data(for: cue).write(to: url)
        return url
    }

    static func data(for cue: String) -> Data {
        let c = cue.lowercased()
        let sr = 44100
        var f0 = 620.0, f1 = 620.0, dur = 0.18, noiseAmt = 0.0, decay = 3.0, harmonic = 0.0
        var swell = false
        if c.contains("whoosh") || c.contains("sweep") || c.contains("swoosh") {
            f0 = 400; f1 = 900; dur = 0.35; noiseAmt = 0.85; decay = 0 // envelope = sin(pi*prog)
        } else if c.contains("tick") || c.contains("click") || c.contains("counter") {
            f0 = 1800; f1 = 1800; dur = 0.06; decay = 6
        } else if c.contains("pop") || c.contains("thock") || c.contains("bang") || c.contains("thud") {
            f0 = 320; f1 = 90; dur = 0.18; decay = 4
        } else if c.contains("ding") || c.contains("chime") || c.contains("bell") {
            f0 = 1318; f1 = 1318; dur = 0.7; decay = 3; harmonic = 0.4
        } else if c.contains("riser") || c.contains("tension") || c.contains("lift") {
            f0 = 240; f1 = 1560; dur = 0.8; decay = 0; swell = true
        } else if c.contains("low") || c.contains("bed") || c.contains("drone") {
            f0 = 98; f1 = 98; dur = 0.9; decay = 1.2; harmonic = 0.3
        }
        let total = max(1, Int(dur * Double(sr)))
        var pcm = Data(capacity: total * 2)
        var phase = 0.0
        for n in 0..<total {
            let prog = Double(n) / Double(total)
            let freq = f0 + (f1 - f0) * prog
            phase += 2 * .pi * freq / Double(sr)
            var v = sin(phase)
            if harmonic > 0 { v += sin(phase * 2) * harmonic }
            if noiseAmt > 0 { v = v * (1 - noiseAmt) + Double.random(in: -1...1) * noiseAmt }
            let env: Double
            if swell { env = prog }
            else if decay == 0 { env = sin(.pi * min(1, prog)) }
            else { env = exp(-decay * prog) }
            let sample = Int16(max(-1, min(1, v * env * 0.55)) * 0.8 * Double(Int16.max))
            pcm.append(contentsOf: [UInt8(sample & 0xff), UInt8((sample >> 8) & 0xff)])
        }
        var wav = Data()
        func tag(_ s: String) { wav.append(contentsOf: Array(s.utf8)) }
        func u32(_ v: UInt32) { wav.append(contentsOf: withUnsafeBytes(of: v.littleEndian) { Array($0) }) }
        func u16(_ v: UInt16) { wav.append(contentsOf: withUnsafeBytes(of: v.littleEndian) { Array($0) }) }
        tag("RIFF"); u32(UInt32(36 + pcm.count)); tag("WAVE"); tag("fmt ")
        u32(16); u16(1); u16(1); u32(UInt32(sr)); u32(UInt32(sr * 2)); u16(2); u16(16)
        tag("data"); u32(UInt32(pcm.count)); wav.append(pcm)
        return wav
    }
}
