import Foundation

/// Locates and runs the ffmpeg command-line tool (installed via Homebrew).
struct FFmpeg {
    let executableURL: URL

    static let installHint = """
    ffmpeg is required for batch processing but was not found.

    To install it (free, one time), open Terminal and run:
        brew install ffmpeg

    If you don't have Homebrew yet, install it first from https://brew.sh
    then run the command above.
    """

    static func locate() -> FFmpeg? {
        let candidates = [
            "/opt/homebrew/bin/ffmpeg",   // Apple Silicon Homebrew
            "/usr/local/bin/ffmpeg",      // Intel Homebrew
            "/opt/local/bin/ffmpeg"       // MacPorts
        ]
        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            return FFmpeg(executableURL: URL(fileURLWithPath: path))
        }
        if let path = which("ffmpeg") {
            return FFmpeg(executableURL: URL(fileURLWithPath: path))
        }
        return nil
    }

    private static func which(_ name: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/which")
        process.arguments = [name]
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        let path = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (path?.isEmpty == false) ? path : nil
    }

    /// Runs ffmpeg with the given arguments, returning exit status and stderr.
    func run(_ arguments: [String]) async throws -> (status: Int32, stderr: String) {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = executableURL
            process.arguments = arguments
            process.standardOutput = FileHandle.nullDevice

            let errPipe = Pipe()
            process.standardError = errPipe

            let collector = DispatchQueue(label: "ffmpeg.stderr")
            var collected = Data()
            errPipe.fileHandleForReading.readabilityHandler = { handle in
                let chunk = handle.availableData
                if !chunk.isEmpty {
                    collector.sync { collected.append(chunk) }
                }
            }

            process.terminationHandler = { proc in
                errPipe.fileHandleForReading.readabilityHandler = nil
                let text = collector.sync { String(data: collected, encoding: .utf8) ?? "" }
                continuation.resume(returning: (proc.terminationStatus, text))
            }

            do {
                try process.run()
            } catch {
                errPipe.fileHandleForReading.readabilityHandler = nil
                continuation.resume(throwing: error)
            }
        }
    }
}
