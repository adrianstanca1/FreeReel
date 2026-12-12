import Foundation
import AVFoundation
import CoreMedia

enum ReelDirs {
    static var exports: URL {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Exports", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    static var voices: URL {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Voices", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
}

/// Record your own voice per scene (AVAudioRecorder → .m4a).
final class SceneRecorder {
    private var recorder: AVAudioRecorder?
    private(set) var isRecording = false

    func start(to url: URL) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default)
        try session.setActive(true)
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC,
                                       AVSampleRateKey: 44100,
                                       AVNumberOfChannelsKey: 1,
                                       AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue]
        recorder = try AVAudioRecorder(url: url, settings: settings)
        recorder?.record(); isRecording = true
    }
    func stop() -> URL? {
        guard let r = recorder else { return nil }
        let url = r.url; r.stop(); recorder = nil; isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false)
        return url
    }
}

/// Tiny playback helper for recorded/TTS scene clips.
final class VoicePlayer {
    private var player: AVAudioPlayer?
    private var synth: AVSpeechSynthesizer? // retained while speaking
    func play(_ url: URL) {
        player = try? AVAudioPlayer(contentsOf: url); player?.play()
    }
    func playText(_ text: String, language: String) {
        let s = AVSpeechSynthesizer(); synth = s
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: language)
        s.speak(u)
    }
    /// Plays the synthesized preview sound for an SFX cue (see SFXSynth).
    func playSFX(_ cue: String) {
        if let url = try? SFXSynth.url(for: cue) { play(url) }
    }
    func stop() { player?.stop(); synth?.stopSpeaking(at: .immediate) }
}

enum TTSError: LocalizedError {
    case missingKeyOrVoiceID, http(Int), emptyAudio
    var errorDescription: String? {
        switch self {
        case .missingKeyOrVoiceID: return "Add your API key + voice ID in Settings (free tiers work)."
        case .http(let c): return "Voice service HTTP \(c)"
        case .emptyAudio: return "Voice service returned no audio"
        }
    }
}

/// Cloud TTS with the user's own keys (interoperability, not cracked
/// accounts). ElevenLabs first, Fish Audio second — caller falls back
/// to recording or device speech preview.
enum CloudTTS {
    static func elevenLabs(text: String, key: String, voiceID: String, into url: URL) async throws {
        guard !key.isEmpty, !voiceID.isEmpty else { throw TTSError.missingKeyOrVoiceID }
        var req = URLRequest(url: URL(string: "https://api.elevenlabs.io/v1/text-to-speech/\(voiceID)")!)
        req.httpMethod = "POST"; req.timeoutInterval = 90
        req.setValue(key, forHTTPHeaderField: "xi-api-key")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("audio/mpeg", forHTTPHeaderField: "Accept")
        let body: [String: Any] = ["text": text, "model_id": "eleven_multilingual_v2",
            "voice_settings": ["stability": 0.5, "similarity_boost": 0.75]]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let h = resp as? HTTPURLResponse, h.statusCode != 200 { throw TTSError.http(h.statusCode) }
        guard !data.isEmpty else { throw TTSError.emptyAudio }
        try data.write(to: url)
    }

    static func fishAudio(text: String, key: String, referenceID: String, into url: URL) async throws {
        guard !key.isEmpty else { throw TTSError.missingKeyOrVoiceID }
        var req = URLRequest(url: URL(string: "https://api.fish.audio/v1/tts")!)
        req.httpMethod = "POST"; req.timeoutInterval = 90
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var body: [String: Any] = ["text": text, "format": "mp3"]
        if !referenceID.isEmpty { body["reference_id"] = referenceID }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let h = resp as? HTTPURLResponse, h.statusCode != 200 { throw TTSError.http(h.statusCode) }
        guard !data.isEmpty else { throw TTSError.emptyAudio }
        try data.write(to: url)
    }

    /// Try ElevenLabs → Fish → throw (caller keeps recorded/device voice).
    static func generate(text: String, config: ProviderConfig, into url: URL) async throws -> String {
        var firstError: Error?
        do {
            try await elevenLabs(text: text, key: KeychainKey.eleven(), voiceID: config.elevenVoiceID, into: url)
            return "ElevenLabs"
        } catch let e as TTSError where e == .missingKeyOrVoiceID {
            firstError = e // not configured — Fish/fallback may still work
        } catch {
            firstError = error // configured but failed — still try Fish
        }
        do {
            try await fishAudio(text: text, key: KeychainKey.fish(), referenceID: config.fishReferenceID, into: url)
            return "Fish Audio"
        } catch {
            throw firstError ?? error
        }
    }
}

/// Muxes the silent slide video + generated music bed + per-scene voice
/// clips into the final MP4 (AVMutableComposition + export session).
enum AudioMuxer {
    static func finalMP4(silentVideo: URL, music: URL?, voices: [(start: Double, url: URL)], title: String) async throws -> URL {
        let comp = AVMutableComposition()
        let vAsset = AVURLAsset(url: silentVideo)
        let vDur = try await vAsset.load(.duration)
        guard let vTrack = try await vAsset.loadTracks(withMediaType: .video).first else { throw ProviderError.badResponse }
        guard let outV = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { throw ProviderError.badResponse }
        try outV.insertTimeRange(CMTimeRange(start: .zero, duration: vDur), of: vTrack, at: .zero, applyTransform: true)

        var mixParams: [AVMutableAudioMixInputParameters] = []
        if let music {
            let mAsset = AVURLAsset(url: music)
            let mDur = try await mAsset.load(.duration)
            if let mTrack = try await mAsset.loadTracks(withMediaType: .audio).first,
               let outA = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                let len = CMTimeMinimum(mDur, vDur)
                try outA.insertTimeRange(CMTimeRange(start: .zero, duration: len), of: mTrack, at: .zero, applyTransform: true)
                let p = AVMutableAudioMixInputParameters(track: outA)
                p.setVolume(0.20, timeRange: CMTimeRange(start: .zero, duration: vDur))
                mixParams.append(p)
            }
        }
        for v in voices {
            let aAsset = AVURLAsset(url: v.url)
            let aDur = try await aAsset.load(.duration)
            let at = CMTime(seconds: v.start, preferredTimescale: 600)
            let remain = CMTimeSubtract(vDur, at)
            if remain.seconds <= 0 { continue }
            let len = CMTimeMinimum(aDur, remain)
            if let aTrack = try await aAsset.loadTracks(withMediaType: .audio).first,
               let outA = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                try outA.insertTimeRange(CMTimeRange(start: .zero, duration: len), of: aTrack, at: at, applyTransform: true)
                let p = AVMutableAudioMixInputParameters(track: outA)
                p.setVolume(1.0, timeRange: CMTimeRange(start: at, duration: len))
                mixParams.append(p)
            }
        }
        if !mixParams.isEmpty {
            let mix = AVMutableAudioMix(); mix.inputParameters = mixParams; comp.audioMix = mix
        }

        let safe = title.replacingOccurrences(of: "[^A-Za-z0-9 -]", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces).prefix(40)
        let outURL = ReelDirs.exports.appendingPathComponent("\(safe.isEmpty ? "freereel" : safe)-final.mp4")
        try? FileManager.default.removeItem(at: outURL)
        guard let session = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality) else {
            throw ProviderError.badResponse
        }
        session.outputURL = outURL; session.outputFileType = .mp4
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            session.exportAsynchronously { c.resume() }
        }
        guard session.status == .completed else { throw (session.error ?? ProviderError.badResponse) }
        return outURL
    }
}
