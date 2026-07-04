import SwiftUI

struct WaveformView: View {
    let peaks: [Float]
    var progress: Double = 0   // 0…1 playhead; 0 hides it

    var body: some View {
        Canvas { context, size in
            guard !peaks.isEmpty else { return }
            let midY = size.height / 2
            let barWidth = size.width / CGFloat(peaks.count)

            var played = Path()
            var remaining = Path()
            let playedBins = Int(progress * Double(peaks.count))

            for (index, peak) in peaks.enumerated() {
                let x = CGFloat(index) * barWidth
                let halfHeight = max(1, CGFloat(peak) * midY * 0.95)
                let rect = CGRect(
                    x: x,
                    y: midY - halfHeight,
                    width: max(0.5, barWidth * 0.8),
                    height: halfHeight * 2
                )
                if index < playedBins {
                    played.addRect(rect)
                } else {
                    remaining.addRect(rect)
                }
            }
            context.fill(remaining, with: .color(.accentColor.opacity(0.45)))
            context.fill(played, with: .color(.accentColor))
        }
    }
}
