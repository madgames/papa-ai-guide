import Foundation
import AVFoundation

/// Reads an audio file and produces per-bin peak values (0…1) for drawing.
enum WaveformLoader {
    /// Longest file we fully scan for a waveform; beyond this we skip it
    /// rather than lock up on an hour-long recording.
    private static let maxScanFrames: AVAudioFramePosition = 48_000 * 60 * 15  // ~15 min at 48k

    static func loadPeaks(url: URL, binCount: Int = 600) async -> [Float]? {
        await Task.detached(priority: .userInitiated) { () -> [Float]? in
            guard let file = try? AVAudioFile(forReading: url) else { return nil }
            let totalFrames = min(file.length, maxScanFrames)
            guard totalFrames > 0, binCount > 0 else { return nil }

            let format = file.processingFormat
            let framesPerBin = max(1, Int(totalFrames) / binCount)
            let chunkFrames: AVAudioFrameCount = 65_536
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunkFrames) else {
                return nil
            }

            var peaks = [Float](repeating: 0, count: binCount)
            var frameCursor = 0

            while file.framePosition < totalFrames {
                do {
                    try file.read(into: buffer, frameCount: chunkFrames)
                } catch {
                    break
                }
                let frames = Int(buffer.frameLength)
                if frames == 0 { break }
                guard let channels = buffer.floatChannelData else { break }
                let channelCount = Int(format.channelCount)

                for frame in 0..<frames {
                    var sample: Float = 0
                    for channel in 0..<channelCount {
                        sample = max(sample, abs(channels[channel][frame]))
                    }
                    let bin = min(binCount - 1, (frameCursor + frame) / framesPerBin)
                    if sample > peaks[bin] { peaks[bin] = sample }
                }
                frameCursor += frames
            }

            // Normalise so quiet files still show a visible shape.
            let maxPeak = peaks.max() ?? 0
            if maxPeak > 0.001 {
                for index in peaks.indices { peaks[index] /= maxPeak }
            }
            return peaks
        }.value
    }
}
