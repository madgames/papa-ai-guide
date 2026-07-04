import Foundation
import AVFoundation

struct ProcessingOptions {
    var normalize = true
    var targetLUFS = -14
    var trimSilence = true
    var addFades = true
    var sampleRate = 44100
    var bitDepth = 16
}

/// Converts every sample to an RMX-safe WAV in a fresh, timestamped
/// "RMX Processed" run folder. Originals are never touched.
@MainActor
final class BatchProcessor: ObservableObject {
    enum ItemState: Equatable {
        case pending
        case running
        case done
        case rejected(String)   // file is broken/unusable — skipped on purpose
        case failed(String)     // ffmpeg errored unexpectedly
    }

    struct Item: Identifiable {
        let id: URL
        let sample: Sample
        var state: ItemState = .pending
        var clippingInOriginal = false
        var note = ""
        var outputRelativePath = ""
    }

    @Published var items: [Item] = []
    @Published var isRunning = false
    @Published var finished = false
    @Published var outputFolder: URL?
    @Published var fatalError: String?

    private var cancelRequested = false

    var completedCount: Int {
        items.filter { $0.state != .pending && $0.state != .running }.count
    }
    var doneCount: Int { items.filter { $0.state == .done }.count }
    var rejectedCount: Int {
        items.filter { if case .rejected = $0.state { return true } else { return false } }.count
    }
    var failedCount: Int {
        items.filter { if case .failed = $0.state { return true } else { return false } }.count
    }
    var clippedCount: Int { items.filter(\.clippingInOriginal).count }

    func cancel() {
        cancelRequested = true
    }

    func run(samples: [Sample], root: URL, options: ProcessingOptions) async {
        guard let ffmpeg = FFmpeg.locate() else {
            fatalError = FFmpeg.installHint
            return
        }

        items = samples.map { Item(id: $0.url, sample: $0) }
        isRunning = true
        finished = false
        cancelRequested = false
        fatalError = nil

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
        let outRoot = root
            .appendingPathComponent("RMX Processed")
            .appendingPathComponent(formatter.string(from: Date()))
        do {
            try FileManager.default.createDirectory(at: outRoot, withIntermediateDirectories: true)
        } catch {
            fatalError = "Could not create output folder: \(error.localizedDescription)"
            isRunning = false
            return
        }
        outputFolder = outRoot

        for index in items.indices {
            if cancelRequested { break }
            items[index].state = .running
            let result = await Self.processOne(
                ffmpeg: ffmpeg,
                sample: items[index].sample,
                outRoot: outRoot,
                options: options
            )
            items[index].state = result.state
            items[index].clippingInOriginal = result.clipping
            items[index].note = result.note
            items[index].outputRelativePath = result.outputRelativePath
        }

        writeReport(to: outRoot)
        isRunning = false
        finished = true
    }

    // MARK: - Per-file pipeline

    private struct OneResult {
        var state: ItemState
        var clipping = false
        var note = ""
        var outputRelativePath = ""
    }

    nonisolated private static func processOne(
        ffmpeg: FFmpeg,
        sample: Sample,
        outRoot: URL,
        options: ProcessingOptions
    ) async -> OneResult {
        let fm = FileManager.default
        let input = sample.url.path
        let quiet = ["-hide_banner", "-nostats", "-v", "error"]

        // 1. Integrity check: fully decode; a broken file fails here.
        guard let check = try? await ffmpeg.run(quiet + ["-i", input, "-f", "null", "-"]) else {
            return OneResult(state: .failed("could not launch ffmpeg"))
        }
        if check.status != 0 {
            return OneResult(state: .rejected(firstLine(of: check.stderr) ?? "unreadable audio"))
        }
        var notes: [String] = []
        if !check.stderr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            notes.append("decode warnings")
        }

        // 2. Clipping detection on the ORIGINAL (volumedetect logs at info level).
        var clipping = false
        if let vd = try? await ffmpeg.run(["-hide_banner", "-nostats", "-i", input,
                                           "-af", "volumedetect", "-f", "null", "-"]),
           vd.status == 0,
           let maxVolume = parseMaxVolume(vd.stderr),
           maxVolume >= -0.05 {
            clipping = true
            notes.append("clipping in original (peak \(String(format: "%.1f", maxVolume)) dB)")
        }

        // 3. Output location: mirror the subfolder, never overwrite.
        var outDir = outRoot
        if !sample.subfolder.isEmpty {
            outDir = outRoot.appendingPathComponent(sample.subfolder)
        }
        do {
            try fm.createDirectory(at: outDir, withIntermediateDirectories: true)
        } catch {
            return OneResult(state: .failed("could not create output subfolder"), clipping: clipping)
        }
        var outURL = outDir.appendingPathComponent(sample.name).appendingPathExtension("wav")
        var suffix = 2
        while fm.fileExists(atPath: outURL.path) {
            outURL = outDir.appendingPathComponent("\(sample.name)-\(suffix)").appendingPathExtension("wav")
            suffix += 1
        }
        let tempURL = outDir.appendingPathComponent(".tmp-\(sample.name)-\(suffix).wav")
        defer { try? fm.removeItem(at: tempURL) }

        // 4. Pass A: decode → trim silence → loudness normalise → RMX-safe WAV.
        let trimChain = "silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.05,"
            + "areverse,"
            + "silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.05,"
            + "areverse"
        var filters: [String] = []
        if options.trimSilence { filters.append(trimChain) }
        if options.normalize { filters.append("loudnorm=I=\(options.targetLUFS):TP=-1.0:LRA=11") }

        let codec = options.bitDepth == 24 ? "pcm_s24le" : "pcm_s16le"
        var passA = quiet + ["-y", "-i", input]
        if !filters.isEmpty { passA += ["-af", filters.joined(separator: ",")] }
        passA += ["-ar", String(options.sampleRate), "-ac", "2", "-c:a", codec, tempURL.path]

        guard let convert = try? await ffmpeg.run(passA) else {
            return OneResult(state: .failed("could not launch ffmpeg"), clipping: clipping)
        }
        if convert.status != 0 {
            return OneResult(state: .failed(firstLine(of: convert.stderr) ?? "conversion failed"),
                             clipping: clipping)
        }

        // 5. Sanity-check the result. A file that was all silence trims to nothing.
        let duration = await duration(of: tempURL)
        if duration < 0.01 {
            return OneResult(state: .rejected("empty after silence trim (file is silent?)"),
                             clipping: clipping)
        }

        // 6. Pass B: short fades (5 ms in, 15 ms out) to kill clicks at the edges.
        if options.addFades && duration > 0.06 {
            let fadeOutStart = max(0, duration - 0.015)
            let fadeFilter = "afade=t=in:st=0:d=0.005,"
                + "afade=t=out:st=\(String(format: "%.4f", fadeOutStart)):d=0.015"
            let passB = quiet + ["-y", "-i", tempURL.path,
                                 "-af", fadeFilter,
                                 "-ar", String(options.sampleRate), "-c:a", codec, outURL.path]
            guard let fade = try? await ffmpeg.run(passB), fade.status == 0 else {
                return OneResult(state: .failed("fade pass failed"), clipping: clipping)
            }
        } else {
            do {
                try fm.moveItem(at: tempURL, to: outURL)
            } catch {
                return OneResult(state: .failed("could not write output file"), clipping: clipping)
            }
        }

        let relative = sample.subfolder.isEmpty
            ? outURL.lastPathComponent
            : "\(sample.subfolder)/\(outURL.lastPathComponent)"
        return OneResult(state: .done, clipping: clipping,
                         note: notes.joined(separator: "; "),
                         outputRelativePath: relative)
    }

    // MARK: - Helpers

    nonisolated private static func duration(of url: URL) async -> Double {
        let asset = AVURLAsset(url: url)
        guard let time = try? await asset.load(.duration) else { return 0 }
        let seconds = CMTimeGetSeconds(time)
        return seconds.isFinite ? seconds : 0
    }

    nonisolated private static func firstLine(of text: String) -> String? {
        text.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty }
    }

    /// Parses "max_volume: -3.2 dB" from volumedetect output.
    nonisolated private static func parseMaxVolume(_ stderr: String) -> Double? {
        for line in stderr.split(separator: "\n") where line.contains("max_volume:") {
            let parts = line.split(separator: ":")
            if let last = parts.last {
                let number = last.replacingOccurrences(of: "dB", with: "")
                    .trimmingCharacters(in: .whitespaces)
                return Double(number)
            }
        }
        return nil
    }

    // MARK: - Report

    private func writeReport(to outRoot: URL) {
        var lines = ["Original,Output,Status,Clipping In Original,Notes"]
        for item in items {
            let status: String
            switch item.state {
            case .done: status = "OK"
            case .rejected(let reason): status = "REJECTED: \(reason)"
            case .failed(let reason): status = "FAILED: \(reason)"
            case .pending, .running: status = "SKIPPED (cancelled)"
            }
            lines.append([
                csv(item.sample.url.path),
                csv(item.outputRelativePath),
                csv(status),
                item.clippingInOriginal ? "YES" : "no",
                csv(item.note)
            ].joined(separator: ","))
        }
        let url = outRoot.appendingPathComponent("report.csv")
        try? lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    private func csv(_ field: String) -> String {
        "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
