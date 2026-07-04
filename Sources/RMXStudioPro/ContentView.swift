import SwiftUI

struct ContentView: View {
    @EnvironmentObject var library: SampleLibrary
    @EnvironmentObject var player: PreviewPlayer

    @State private var selectedID: Sample.ID?
    @State private var waveformPeaks: [Float]?
    @State private var waveformTask: Task<Void, Never>?

    @State private var renamingSample: Sample?
    @State private var renameText = ""
    @State private var renameError: String?
    @State private var showProcessing = false

    private var selectedSample: Sample? {
        library.samples.first { $0.id == selectedID }
    }

    var body: some View {
        VStack(spacing: 0) {
            if library.folderURL == nil {
                emptyState
            } else {
                sampleTable
                Divider()
                detailPane
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button {
                    library.promptForFolder()
                } label: {
                    Label("Open Folder", systemImage: "folder")
                }
                .help("Choose a folder of audio samples (⌘O)")
            }
            ToolbarItem(placement: .principal) {
                if let folder = library.folderURL {
                    Text(folder.lastPathComponent)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
            }
            ToolbarItem {
                Button {
                    showProcessing = true
                } label: {
                    Label("Process All", systemImage: "wand.and.stars")
                }
                .disabled(library.samples.isEmpty)
                .help("Batch-convert every listed sample to RMX-safe WAV")
            }
        }
        .onChange(of: selectedID) { _ in
            loadWaveformForSelection()
        }
        .onChange(of: library.samples) { _ in
            // Selection may point at a renamed/removed file.
            if selectedSample == nil { selectedID = nil; waveformPeaks = nil }
        }
        .sheet(item: $renamingSample) { sample in
            renameSheet(for: sample)
        }
        .overlay(alignment: .bottom) {
            if let message = player.errorMessage ?? library.errorMessage {
                errorBanner(message)
            }
        }
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "waveform.badge.magnifyingglass")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("RMX Studio Pro")
                .font(.largeTitle.bold())
            Text("Open a folder of audio samples to get started.")
                .foregroundStyle(.secondary)
            Button {
                library.promptForFolder()
            } label: {
                Label("Open Folder…", systemImage: "folder")
                    .font(.title3)
                    .padding(.horizontal, 8)
            }
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Sample list

    private var sampleTable: some View {
        Table(library.samples, selection: $selectedID) {
            TableColumn("") { sample in
                Button {
                    player.toggle(sample.url)
                } label: {
                    Image(systemName: player.isPlaying(sample.url) ? "stop.circle.fill" : "play.circle")
                        .font(.title3)
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
                .help(player.isPlaying(sample.url) ? "Stop preview" : "Play preview")
            }
            .width(32)

            TableColumn("Name") { sample in
                Text(sample.displayName)
                    .fontWeight(player.isPlaying(sample.url) ? .semibold : .regular)
            }

            TableColumn("Folder") { sample in
                Text(sample.subfolder.isEmpty ? "—" : sample.subfolder)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
            }

            TableColumn("Format") { sample in
                Text(sample.fileExtension.uppercased())
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
            .width(60)

            TableColumn("Duration") { sample in
                Text(sample.formattedDuration)
                    .monospacedDigit()
            }
            .width(70)

            TableColumn("Size") { sample in
                Text(sample.formattedSize)
                    .foregroundStyle(.secondary)
            }
            .width(80)
        }
        .contextMenu(forSelectionType: Sample.ID.self) { ids in
            if let id = ids.first, let sample = library.samples.first(where: { $0.id == id }) {
                Button(player.isPlaying(sample.url) ? "Stop" : "Play") {
                    player.toggle(sample.url)
                }
                Button("Rename…") { beginRename(sample) }
                Button("Reveal in Finder") { library.revealInFinder(sample) }
            }
        } primaryAction: { ids in
            if let id = ids.first, let sample = library.samples.first(where: { $0.id == id }) {
                player.toggle(sample.url)
            }
        }
        // Attached here (not to the outer VStack) so it can coexist with the rename sheet.
        .sheet(isPresented: $showProcessing) {
            ProcessingSheet()
                .environmentObject(library)
        }
    }

    // MARK: - Detail pane

    private var detailPane: some View {
        Group {
            if let sample = selectedSample {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(sample.displayName)
                                .font(.headline)
                                .lineLimit(1)
                            Text("\(sample.fileExtension.uppercased())  ·  \(sample.formattedDuration)  ·  \(sample.formattedSize)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            player.toggle(sample.url)
                        } label: {
                            Label(
                                player.isPlaying(sample.url) ? "Stop" : "Play",
                                systemImage: player.isPlaying(sample.url) ? "stop.fill" : "play.fill"
                            )
                        }
                        .keyboardShortcut(.space, modifiers: [])
                        Button("Rename…") { beginRename(sample) }
                        Button {
                            library.revealInFinder(sample)
                        } label: {
                            Label("Reveal in Finder", systemImage: "magnifyingglass")
                        }
                    }

                    if let peaks = waveformPeaks {
                        WaveformView(
                            peaks: peaks,
                            progress: player.isPlaying(sample.url) ? player.progress : 0
                        )
                        .frame(height: 80)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                    } else {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.primary.opacity(0.04))
                            .frame(height: 80)
                            .overlay {
                                ProgressView().controlSize(.small)
                            }
                    }
                }
                .padding(12)
            } else {
                Text("Select a sample to see its waveform.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(24)
            }
        }
        .frame(height: 140)
    }

    // MARK: - Rename sheet

    private func beginRename(_ sample: Sample) {
        renameText = sample.name
        renameError = nil
        renamingSample = sample
    }

    private func renameSheet(for sample: Sample) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Rename Sample").font(.headline)
            HStack(spacing: 4) {
                TextField("New name", text: $renameText)
                    .textFieldStyle(.roundedBorder)
                    .frame(minWidth: 260)
                    .onSubmit { commitRename(sample) }
                Text(".\(sample.fileExtension)")
                    .foregroundStyle(.secondary)
            }
            if let renameError {
                Text(renameError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button("Cancel") { renamingSample = nil }
                    .keyboardShortcut(.cancelAction)
                Button("Rename") { commitRename(sample) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 380)
    }

    private func commitRename(_ sample: Sample) {
        if player.isPlaying(sample.url) { player.stop() }
        do {
            try library.rename(sample, to: renameText)
            renamingSample = nil
            // Re-select the renamed file so the detail pane follows it.
            let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
            if let renamed = library.samples.first(where: { $0.name == trimmed }) {
                selectedID = renamed.id
            }
        } catch {
            renameError = error.localizedDescription
        }
    }

    // MARK: - Waveform

    private func loadWaveformForSelection() {
        waveformTask?.cancel()
        waveformPeaks = nil
        guard let sample = selectedSample else { return }
        let url = sample.url
        waveformTask = Task {
            let peaks = await WaveformLoader.loadPeaks(url: url)
            if !Task.isCancelled, selectedSample?.url == url {
                waveformPeaks = peaks ?? []
            }
        }
    }

    // MARK: - Errors

    private func errorBanner(_ message: String) -> some View {
        Text(message)
            .font(.callout)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.red.opacity(0.12), in: Capsule())
            .overlay(Capsule().strokeBorder(.red.opacity(0.4)))
            .padding(.bottom, 12)
            .transition(.opacity)
    }
}
