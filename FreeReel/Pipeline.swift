import Foundation
import UIKit
import AVFoundation
import CoreMedia
import CoreVideo

enum Pipeline {

    /// Script text → planned scenes (numbering stripped, shots/SFX filled).
    static func scenes(from script: String, style: VideoStyle, topic: String) -> [Scene] {
        let lines = cleanLines(script)
        let raw = (lines.isEmpty ? ["Your story starts here."] : lines)
            .map { Scene(narration: $0, caption: caption(for: $0)) }
        return Production.plan(raw, style: style, topic: topic)
    }

    static func caption(for line: String) -> String {
        let words = line.split(separator: " ")
        return words.count > 9 ? words.prefix(9).joined(separator: " ") + "…" : line
    }

    /// Silent slides MP4 (H.264). Each scene renders via StyleRenderer.
    static func exportMP4(scenes: [Scene], style: VideoStyle, format: VideoFormat, title: String) async throws -> URL {
        let (w, h) = format.size
        let safe = title.replacingOccurrences(of: "[^A-Za-z0-9 -]", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces).prefix(40)
        let url = ReelDirs.exports.appendingPathComponent("\(safe.isEmpty ? "freereel" : safe)-\(Int(Date().timeIntervalSince1970)).mp4")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let settings: [String: Any] = [AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: w, AVVideoHeightKey: h,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 8_000_000]]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        let attrs: [String: Any] = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: attrs)
        guard writer.canAdd(input) else { throw ProviderError.badResponse }
        writer.add(input); writer.startWriting(); writer.startSession(atSourceTime: .zero)

        var t = CMTime.zero
        let ci = CIContext()
        for (i, scene) in scenes.enumerated() {
            let img = StyleRenderer.render(scene: scene, index: i, total: scenes.count, style: style, size: (w, h))
            guard let cg = img.cgImage else { continue }
            var buf: CVPixelBuffer?
            if let pool = adaptor.pixelBufferPool { CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buf) }
            guard let buf else { continue }
            CVPixelBufferLockBaseAddress(buf, [])
            ci.render(CIImage(cgImage: cg), to: buf)
            CVPixelBufferUnlockBaseAddress(buf, [])
            while !input.isReadyForMoreMediaData {
                if writer.status == .failed { break }
                try await Task.sleep(nanoseconds: 20_000_000)
            }
            if writer.status == .failed { break }
            adaptor.append(buf, withPresentationTime: t)
            t = CMTimeAdd(t, CMTime(seconds: scene.seconds, preferredTimescale: 600))
        }
        input.markAsFinished()
        await withCheckedContinuation { writer.finishWriting { $0.resume() } }
        if writer.status != .completed { throw (writer.error ?? ProviderError.badResponse) }
        return url
    }

    /// Full render: silent slides → generated music bed + per-scene voice
    /// clips (recorded/TTS) placed at each scene's start → final MP4.
    static func exportFinal(project: Project, config: ProviderConfig) async throws -> URL {
        let silent = try await exportMP4(scenes: project.scenes, style: project.style,
                                         format: project.format, title: project.topic)
        let total = max(4, project.totalSeconds)
        let music = config.musicEnabled ? try? MusicBed.generate(seconds: total + 2, title: project.topic) : nil
        var voices: [(start: Double, url: URL)] = []
        var at = 0.0
        for s in project.scenes {
            if let p = s.voicePath { voices.append((at, URL(fileURLWithPath: p))) }
            at += s.seconds
        }
        return try await AudioMuxer.finalMP4(silentVideo: silent, music: music, voices: voices, title: project.topic)
    }
}
