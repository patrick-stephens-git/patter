import SwiftUI

/// Live audio waveform: a row of thin bars mirrored above/below center, each
/// tracking a recent moment's volume — dot-thin at rest, stretching taller
/// with volume, similar to Claude's own voice-capture indicator. Built from
/// the same rolling energy history the old single-bar level meter used.
struct WaveformView: View {
    let relativeEnergy: [Float]

    private let barWidth: CGFloat = 2
    private let barSpacing: CGFloat = 2.5
    private let minBarHeight: CGFloat = 2

    private func recentSamples(count: Int) -> [Float] {
        let suffix = relativeEnergy.suffix(count)
        let padding = [Float](repeating: 0, count: max(0, count - suffix.count))
        return padding + suffix
    }

    var body: some View {
        GeometryReader { geometry in
            let barCount = max(1, Int(geometry.size.width / (barWidth + barSpacing)))
            let samples = recentSamples(count: barCount)
            HStack(alignment: .center, spacing: barSpacing) {
                ForEach(Array(samples.enumerated()), id: \.offset) { _, energy in
                    Capsule()
                        .fill(.tint)
                        .frame(width: barWidth, height: barHeight(for: energy, in: geometry))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .animation(.easeOut(duration: 0.12), value: samples)
        }
        .frame(height: 32)
    }

    private func barHeight(for energy: Float, in geometry: GeometryProxy) -> CGFloat {
        let clamped = CGFloat(min(max(energy, 0), 1))
        return max(minBarHeight, clamped * geometry.size.height)
    }
}
