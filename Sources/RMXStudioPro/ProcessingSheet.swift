import SwiftUI
import AppKit

struct ProcessingSheet: View {
    @EnvironmentObject var library: SampleLibrary
    @Environment(\.dismiss) private var dismiss
    @StateObject private var processor = BatchProcessor()
    @State private var options = ProcessingOptions()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label("Batch Process → RMX-safe WAV", systemImage: "wand.and.stars")
                    .font(.title3.bold())
                Spacer()
            }
            .padding()

            Divider()

            if let fatal = processor.fatalError {
                fatalErrorView(fatal)
            } else if !processor.isRunning && !processor.finished {
                optionsForm
            } else {
                progressView
            }
        }
        .frame(width: 600, height: 520)
    }

    // MARK: - Options

    private var optionsForm: some View {
        VStack(alignment: .leading, spacing: 0) {
            Form {
                Section {
                    Toggle("Normalise loudness", isOn: $options.normalize)
                    Picker("Target loudness", selection: $options.targetLUFS) {
                        Text("-12 LUFS (louder)").tag(-12)
                        Text("-14 LUFS (recommended)").tag(-14)
                        Text("-16 LUFS (quieter)").tag(-16)
                    }
                    .disabled(!options.normalize)

                    Toggle("Trim leading/trailing silence", isOn: $options.trimSilence)
                    Toggle("Add short fades (kills clicks)", isOn: $options.addFades)

                    Picker("Sample rate", selection: $options.sampleRate) {
                        Text("44.1 kHz (recommended)").tag(44100)
                        Text("48 kHz").tag(48000)
                    }
                    Picker("Bit depth", selection: $options.bitDepth) {
                        Text("16-bit (recommended)").tag(16)
                        Text("24-bit").tag(24)
                    }
                }
            }
            .formStyle(.grouped)

            VStack(alignment: .leading, spacing: 4) {
                Label("Your original files are never changed.", systemImage: "lock.shield")
                Label("Output goes to a new dated folder inside “RMX Processed”. Every run keeps its own folder, so previous runs are your backups.", systemImage: "folder.badge.plus")
                Label("Broken files are rejected and listed in report.csv.", systemImage: "exclamationmark.triangle")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal)

            HStack {
                Text("\(library.samples.count) samples will be processed.")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Start") {
                    guard let root = library.folderURL else { return }
                    let samples = library.samples
                    let opts = options
                    Task { await processor.run(samples: samples, root: root, options: opts) }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(library.samples.isEmpty)
            }
            .padding()
        }
    }

    // MARK: - Progress / results

    private var progressView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                if processor.isRunning {
                    ProgressView(value: Double(processor.completedCount),
                                 total: Double(max(1, processor.items.count)))
                    Text("\(processor.completedCount)/\(processor.items.count)")
                        .monospacedDigit()
                } else {
                    Label(summaryText, systemImage: processor.rejectedCount + processor.failedCount == 0
                          ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.headline)
                }
                Spacer()
            }
            .padding()

            List(processor.items) { item in
                HStack(spacing: 8) {
                    stateIcon(item.state)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.sample.displayName).lineLimit(1)
                        if !detailText(item).isEmpty {
                            Text(detailText(item))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    if item.clippingInOriginal {
                        Text("CLIP")
                            .font(.caption2.bold())
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(.orange.opacity(0.2), in: Capsule())
                            .foregroundStyle(.orange)
                    }
                }
            }

            Divider()

            HStack {
                if let out = processor.outputFolder, processor.finished {
                    Button {
                        NSWorkspace.shared.open(out)
                    } label: {
                        Label("Open Output Folder", systemImage: "folder")
                    }
                }
                Spacer()
                if processor.isRunning {
                    Button("Stop After Current File") { processor.cancel() }
                } else {
                    Button("Close") { dismiss() }
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding()
        }
    }

    private var summaryText: String {
        var parts = ["\(processor.doneCount) converted"]
        if processor.rejectedCount > 0 { parts.append("\(processor.rejectedCount) rejected") }
        if processor.failedCount > 0 { parts.append("\(processor.failedCount) failed") }
        if processor.clippedCount > 0 { parts.append("\(processor.clippedCount) had clipping") }
        return parts.joined(separator: " · ")
    }

    private func detailText(_ item: BatchProcessor.Item) -> String {
        switch item.state {
        case .done:
            return item.note.isEmpty ? item.outputRelativePath : "\(item.outputRelativePath) — \(item.note)"
        case .rejected(let reason):
            return "Rejected: \(reason)"
        case .failed(let reason):
            return "Failed: \(reason)"
        case .pending, .running:
            return ""
        }
    }

    @ViewBuilder
    private func stateIcon(_ state: BatchProcessor.ItemState) -> some View {
        switch state {
        case .pending:
            Image(systemName: "circle").foregroundStyle(.tertiary)
        case .running:
            ProgressView().controlSize(.small)
        case .done:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .rejected:
            Image(systemName: "nosign").foregroundStyle(.orange)
        case .failed:
            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
        }
    }

    // MARK: - ffmpeg missing

    private func fatalErrorView(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Can't start batch processing", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.orange)
            Text(message)
                .font(.body.monospaced())
                .textSelection(.enabled)
            HStack {
                Button("Copy Install Command") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString("brew install ffmpeg", forType: .string)
                }
                Spacer()
                Button("Close") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding()
        .frame(maxHeight: .infinity, alignment: .top)
    }
}
