import Foundation

struct Sample: Identifiable, Equatable {
    let id: URL          // the file URL is the stable identity
    var url: URL
    var name: String     // filename without extension
    var fileExtension: String
    var fileSizeBytes: Int64
    var subfolder: String         // path relative to the opened folder, "" if at top level
    var duration: TimeInterval?   // filled in asynchronously

    init(url: URL, fileSizeBytes: Int64, subfolder: String = "") {
        self.id = url
        self.url = url
        self.name = url.deletingPathExtension().lastPathComponent
        self.fileExtension = url.pathExtension.lowercased()
        self.fileSizeBytes = fileSizeBytes
        self.subfolder = subfolder
        self.duration = nil
    }

    var displayName: String { name }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }

    var formattedDuration: String {
        guard let duration else { return "…" }
        let totalSeconds = Int(duration.rounded())
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        if duration < 10 {
            return String(format: "%.2fs", duration)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }
}
