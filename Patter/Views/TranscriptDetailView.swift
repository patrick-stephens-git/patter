import SwiftUI

struct TranscriptDetailView: View {
    var recordingController: RecordingController
    let selectedTranscript: Transcript?

    var body: some View {
        if recordingController.phase != .idle {
            ScrollViewReader { scrollProxy in
                ScrollView {
                    Text(displayText)
                        .foregroundStyle(isWaitingForSpeech ? .secondary : .primary)
                        .italic(isWaitingForSpeech)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .id(Self.liveTextBottomID)
                }
                .onChange(of: recordingController.liveText) {
                    withAnimation(.easeOut(duration: 0.15)) {
                        scrollProxy.scrollTo(Self.liveTextBottomID, anchor: .bottom)
                    }
                }
            }
        } else if let transcript = selectedTranscript {
            ScrollView {
                Text(transcript.text)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
        } else {
            switch recordingController.modelPreparationState {
            case .notStarted, .downloading, .loading:
                ModelPreparationStatusView(state: recordingController.modelPreparationState)
            case .failed(let message):
                ContentUnavailableView {
                    Label("Speech Model Failed to Load", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    Button("Retry", action: recordingController.retryModelPreparation)
                }
            case .ready:
                ContentUnavailableView(
                    "No Transcript Selected",
                    systemImage: "waveform",
                    description: Text("Press the record button below to start a new capture, or select a saved transcript from the sidebar.")
                )
            }
        }
    }

    /// Exact string WhisperKit's `AudioStreamTranscriber` sets internally
    /// while no speech has been detected yet — not something this app
    /// generates itself, so it must match that literal to be recognized.
    private static let whisperKitWaitingPlaceholder = "Waiting for speech..."
    private static let liveTextBottomID = "liveTextBottom"

    private var isWaitingForSpeech: Bool {
        recordingController.liveText.isEmpty || recordingController.liveText == Self.whisperKitWaitingPlaceholder
    }

    private var displayText: String {
        recordingController.liveText.isEmpty ? "Listening…" : recordingController.liveText
    }
}

private struct ModelPreparationStatusView: View {
    let state: ModelPreparationState

    var body: some View {
        VStack(spacing: 16) {
            switch state {
            case .downloading(let progress):
                ProgressView(value: progress)
                    .frame(width: 240)
                Text("Downloading speech model… \(Int(progress * 100))%")
                    .foregroundStyle(.secondary)
                Text("First run only — requires internet. After this, transcription runs fully offline.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)
            case .loading:
                ProgressView()
                Text("Preparing speech model…")
                    .foregroundStyle(.secondary)
            default:
                ProgressView()
                Text("Preparing speech model…")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
