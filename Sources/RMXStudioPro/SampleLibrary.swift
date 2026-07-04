import Foundation
import AppKit
import AVFoundation

@MainActor
final class SampleLibrary: ObservableObject {
    @Published var folderURL: URL?
    @Published var samples: [Sample] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    /// Audio formats macOS can decode natively with AVFoundation.
    static let supportedExtensions: Set<String> = [
        "wav", "aif", "aiff", "mp3", "m4a", "aac", "caf", "flac"
    ]

    // MARK: - Folder loading

    func promptForFolder() {
        let panel = NSOpenPanel()
        panel.title = "Choose a folder of audio samples"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Open Folder"
        if panel.runModal() == .OK, let url = panel.url {
            loadFolder(url)
        }
    }

    func loadFolder(_ url: URL) {
        folderURL = url
        errorMessage = nil
        isLoading = true
        samples = []

        let fm = FileManager.default
        do {
            let contents = try fm.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
                options: [.skipsHiddenFiles]
            )
            var found: [Sample] = []
            for fileURL in contents {
                let ext = fileURL.pathExtension.lowercased()
                guard Self.supportedExtensions.contains(ext) else { continue }
                let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
                guard values?.isRegularFile == true else { continue }
                let size = Int64(values?.fileSize ?? 0)
                found.append(Sample(url: fileURL, fileSizeBytes: size))
            }
            found.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            samples = found
            isLoading = false
            if found.isEmpty {
                errorMessage = "No audio files found in this folder. Supported: \(Self.supportedExtensions.sorted().joined(separator: ", "))"
            }
            loadDurations()
        } catch {
            isLoading = false
            errorMessage = "Could not read folder: \(error.localizedDescription)"
        }
    }

    private func loadDurations() {
        let urls = samples.map(\.url)
        Task {
            for url in urls {
                let seconds: TimeInterval? = await Self.readDuration(of: url)
                if let index = samples.firstIndex(where: { $0.url == url }) {
                    samples[index].duration = seconds
                }
            }
        }
    }

    nonisolated private static func readDuration(of url: URL) async -> TimeInterval? {
        let asset = AVURLAsset(url: url)
        guard let duration = try? await asset.load(.duration) else { return nil }
        let seconds = CMTimeGetSeconds(duration)
        return seconds.isFinite ? seconds : nil
    }

    // MARK: - Rename

    enum RenameError: LocalizedError {
        case emptyName
        case invalidCharacters
        case alreadyExists(String)
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .emptyName:
                return "The name can't be empty."
            case .invalidCharacters:
                return "The name can't contain \"/\" or \":\"."
            case .alreadyExists(let name):
                return "A file named \"\(name)\" already exists in this folder."
            case .failed(let reason):
                return "Rename failed: \(reason)"
            }
        }
    }

    /// Renames the file on disk, keeping its extension. Never overwrites.
    func rename(_ sample: Sample, to newName: String) throws {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw RenameError.emptyName }
        guard !trimmed.contains("/"), !trimmed.contains(":") else {
            throw RenameError.invalidCharacters
        }
        guard trimmed != sample.name else { return }

        let destination = sample.url
            .deletingLastPathComponent()
            .appendingPathComponent(trimmed)
            .appendingPathExtension(sample.fileExtension)

        let fm = FileManager.default
        guard !fm.fileExists(atPath: destination.path) else {
            throw RenameError.alreadyExists(destination.lastPathComponent)
        }
        do {
            try fm.moveItem(at: sample.url, to: destination)
        } catch {
            throw RenameError.failed(error.localizedDescription)
        }

        if let index = samples.firstIndex(of: sample) {
            var updated = Sample(url: destination, fileSizeBytes: sample.fileSizeBytes)
            updated.duration = sample.duration
            samples[index] = updated
            samples.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    // MARK: - Finder

    func revealInFinder(_ sample: Sample) {
        NSWorkspace.shared.activateFileViewerSelecting([sample.url])
    }
}
