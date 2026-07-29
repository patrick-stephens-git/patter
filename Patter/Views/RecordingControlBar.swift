import SwiftUI

/// Bottom-anchored recording controls — a single fixed-height section (so it
/// never shifts as its content changes) with one circular button always
/// living at the trailing edge: mic (nothing selected) → stop (recording,
/// with the live waveform filling the leading space) → copy (once a
/// transcript, just-recorded or picked from the sidebar, is being viewed).
/// Finishing shows a centered progress indicator while the final decode runs.
struct RecordingControlBar: View {
    var recordingController: RecordingController
    let selectedTranscript: Transcript?

    private let buttonDiameter: CGFloat = 34
    private let barHeight: CGFloat = 64

    var body: some View {
        HStack(spacing: 16) {
            switch recordingController.phase {
            case .idle:
                Spacer(minLength: 0)
                if let selectedTranscript {
                    Button {
                        recordingController.copyToClipboardWithToast(selectedTranscript.text)
                    } label: {
                        Image(systemName: "doc.on.doc.fill")
                            .font(.body)
                            .foregroundStyle(.white)
                            .frame(width: buttonDiameter, height: buttonDiameter)
                            .background(Circle().fill(.tint))
                    }
                    .buttonStyle(.plain)
                    .help("Copy transcript")
                } else {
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
                }

            case .recording:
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

            case .finishing:
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Finalizing transcript…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal)
        .frame(height: barHeight)
        .animation(.easeInOut(duration: 0.2), value: recordingController.phase)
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
