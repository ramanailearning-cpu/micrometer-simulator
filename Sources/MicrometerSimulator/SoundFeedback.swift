import AppKit
import Foundation

@MainActor
final class SoundFeedback {
    static let shared = SoundFeedback()

    private let tickWavData: Data
    private let ratchetWavData: Data
    private let lockWavData: Data
    private var lastTickTime: TimeInterval = 0

    private init() {
        self.tickWavData = Self.makeClickWav(frequency: 2400, durationMs: 8, amplitude: 0.14)
        self.ratchetWavData = Self.makeClickWav(frequency: 1450, durationMs: 18, amplitude: 0.28)
        self.lockWavData = Self.makeClickWav(frequency: 980, durationMs: 22, amplitude: 0.24)
    }

    func playFineTick(enabled: Bool) {
        guard enabled else { return }
        let now = Date.timeIntervalSinceReferenceDate
        guard now - lastTickTime > 0.035 else { return }
        lastTickTime = now
        NSSound(data: tickWavData)?.play()
    }

    func playRatchetContact(enabled: Bool) {
        guard enabled else { return }
        let now = Date.timeIntervalSinceReferenceDate
        guard now - lastTickTime > 0.09 else { return }
        lastTickTime = now
        NSSound(data: ratchetWavData)?.play()
    }

    func playLockToggle(enabled: Bool) {
        guard enabled else { return }
        NSSound(data: lockWavData)?.play()
    }

    private static func makeClickWav(frequency: Double, durationMs: Double, amplitude: Double) -> Data {
        let sampleRate = 44_100
        let sampleCount = max(1, Int(Double(sampleRate) * durationMs / 1000.0))
        var pcm = Data(capacity: sampleCount * 2)

        for i in 0..<sampleCount {
            let t = Double(i) / Double(sampleRate)
            let progress = Double(i) / Double(sampleCount)
            // Fast attack, exponential decay metallic click
            let envelope = exp(-progress * 9.0) * min(1.0, progress * 18.0)
            let wave = sin(2.0 * .pi * frequency * t) + 0.45 * sin(2.0 * .pi * frequency * 2.31 * t)
            let sample = max(-1.0, min(1.0, wave * envelope * amplitude))
            var int16 = Int16(sample * Double(Int16.max)).littleEndian
            withUnsafeBytes(of: &int16) { pcm.append(contentsOf: $0) }
        }

        var wav = Data()
        let dataSize = UInt32(pcm.count)
        let chunkSize = 36 + dataSize

        func appendUInt32(_ value: UInt32) {
            var v = value.littleEndian
            withUnsafeBytes(of: &v) { wav.append(contentsOf: $0) }
        }
        func appendUInt16(_ value: UInt16) {
            var v = value.littleEndian
            withUnsafeBytes(of: &v) { wav.append(contentsOf: $0) }
        }

        wav.append(contentsOf: "RIFF".utf8)
        appendUInt32(chunkSize)
        wav.append(contentsOf: "WAVE".utf8)
        wav.append(contentsOf: "fmt ".utf8)
        appendUInt32(16) // PCM fmt chunk size
        appendUInt16(1)  // PCM format
        appendUInt16(1)  // Mono
        appendUInt32(UInt32(sampleRate))
        appendUInt32(UInt32(sampleRate * 2)) // Byte rate
        appendUInt16(2)  // Block align
        appendUInt16(16) // Bits per sample
        wav.append(contentsOf: "data".utf8)
        appendUInt32(dataSize)
        wav.append(pcm)
        return wav
    }
}
