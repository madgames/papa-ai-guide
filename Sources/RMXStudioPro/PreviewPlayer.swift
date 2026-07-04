import Foundation
import AVFoundation

/// Simple one-at-a-time preview player. AVAudioPlayer natively decodes
/// every format in SampleLibrary.supportedExtensions.
@MainActor
final class PreviewPlayer: NSObject, ObservableObject {
    @Published private(set) var playingURL: URL?
    @Published var errorMessage: String?

    private var player: AVAudioPlayer?
    private var pollTimer: Timer?
    @Published private(set) var progress: Double = 0   // 0…1 for the playing file

    func isPlaying(_ url: URL) -> Bool {
        playingURL == url
    }

    func toggle(_ url: URL) {
        if isPlaying(url) {
            stop()
        } else {
            play(url)
        }
    }

    func play(_ url: URL) {
        stop()
        errorMessage = nil
        do {
            let newPlayer = try AVAudioPlayer(contentsOf: url)
            newPlayer.delegate = self
            newPlayer.prepareToPlay()
            newPlayer.play()
            player = newPlayer
            playingURL = url
            startPolling()
        } catch {
            errorMessage = "Can't play \(url.lastPathComponent): \(error.localizedDescription)"
        }
    }

    func stop() {
        player?.stop()
        player = nil
        playingURL = nil
        progress = 0
        pollTimer?.invalidate()
        pollTimer = nil
    }

    private func startPolling() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let player = self.player, player.duration > 0 else { return }
                self.progress = player.currentTime / player.duration
            }
        }
    }
}

extension PreviewPlayer: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.stop()
        }
    }
}
