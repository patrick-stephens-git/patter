import SwiftUI

/// Content hosted inside the floating overlay panel: a capsule that's just a
/// mic button at idle, widens to show the live waveform + a stop button while
/// recording, and shrinks to a small spinner while the transcript finalizes.
/// Mirrors `RecordingControlBar`'s phase handling but has no selected
/// transcript / copy state — the overlay only ever starts and stops capture.
struct OverlayControlView: View {
    var recordingController: RecordingController

    private let buttonDiameter: CGFloat = 34

    var body: some View {
        ZStack {
            Capsule()
                .fill(.regularMaterial)
            content
                .padding(.horizontal, 11)
        }
        .animation(.easeInOut(duration: 0.2), value: recordingController.phase)
    }

    @ViewBuilder
    private var content: some View {
        switch recordingController.phase {
        case .idle:
            Button(action: recordingController.toggleRecording) {
                Image(systemName: "mic.fill")
                    .font(.body)
                    .foregroundStyle(.white)
                    .frame(width: buttonDiameter, height: buttonDiameter)
                    .background(Circle().fill(.tint))
            }
            .buttonStyle(.plain)
            .disabled(recordingController.modelPreparationState != .ready)
            .help(recordHelpText)

        case .recording:
            HStack(spacing: 12) {
                WaveformView(relativeEnergy: recordingController.relativeEnergy)
                Button(action: recordingController.toggleRecording) {
                    Image(systemName: "stop.fill")
                        .font(.body)
                        .foregroundStyle(.white)
                        .frame(width: buttonDiameter, height: buttonDiameter)
                        .background(Circle().fill(.red))
                }
                .buttonStyle(.plain)
                .help("Stop recording")
            }

        case .finishing:
            ProgressView()
                .controlSize(.small)
        }
    }

    private var recordHelpText: String {
        switch recordingController.modelPreparationState {
        case .notStarted, .downloading, .loading:
            return "Preparing local speech model…"
        case .failed(let message):
            return "Speech model failed to load: \(message)"
        case .ready:
            return "Start recording"
        }
    }
}
