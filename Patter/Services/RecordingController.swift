import Foundation
import Observation

enum RecordingPhase: Equatable {
    case idle
    case recording
    case finishing
}

/// Main-actor pinned so `phase` (and anything driven off it, like the
/// overlay panel's direct AppKit resize calls) only ever changes on the
/// main thread — `startRecording`/`stopRecording` are async and would
/// otherwise resume on a background executor.
@MainActor
@Observable
final class RecordingController {
    private(set) var phase: RecordingPhase = .idle {
        didSet { onPhaseChange?(phase) }
    }
    private(set) var micPermissionDenied = false
    private(set) var showCopiedToast = false
    private var copiedToastTask: Task<Void, Never>?

    let audioCaptureService = AudioCaptureService()
    let transcriptionService: TranscriptionService
    let pasteService = PasteService()

    var liveText: String { transcriptionService.liveText }
    var modelPreparationState: ModelPreparationState { transcriptionService.preparationState }
    var relativeEnergy: [Float] { audioCaptureService.relativeEnergy }

    var onFinished: ((String) -> Void)?
    /// Lets the floating overlay panel resize itself as recording state changes.
    var onPhaseChange: ((RecordingPhase) -> Void)?

    init() {
        transcriptionService = TranscriptionService(audioProcessor: audioCaptureService.audioProcessor)
        Task { await transcriptionService.prepareModel() }
    }

    func retryModelPreparation() {
        Task { await transcriptionService.retryPreparingModel() }
    }

    /// Copies `text` to the clipboard and shows the "Copied to Clipboard"
    /// toast — used both automatically when a recording finishes and from
    /// the manual Copy button on a saved transcript.
    func copyToClipboardWithToast(_ text: String) {
        pasteService.copyToClipboard(text)

        copiedToastTask?.cancel()
        showCopiedToast = true
        copiedToastTask = Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            guard !Task.isCancelled else { return }
            showCopiedToast = false
        }
    }

    func toggleRecording() {
        switch phase {
        case .idle:
            Task { await startRecording() }
        case .recording:
            Task { await stopRecording() }
        case .finishing:
            break
        }
    }

    private func startRecording() async {
        let granted = await AudioCaptureService.requestMicrophonePermission()
        guard granted else {
            micPermissionDenied = true
            return
        }
        micPermissionDenied = false

        do {
            try transcriptionService.startRecording()
            phase = .recording
            audioCaptureService.startPollingEnergy()
        } catch {
            phase = .idle
        }
    }

    private func stopRecording() async {
        phase = .finishing
        audioCaptureService.stopPollingEnergy()
        let finalText = await transcriptionService.stopRecording()
        phase = .idle

        // Every stopped recording gets a saved transcript, even one that
        // decodes to no text at all — a decode failure or a VAD/threshold
        // miscall must never look indistinguishable from "nothing was
        // recorded." An empty entry is harmless clutter the user can delete
        // from the sidebar; a silently dropped recording is data loss.
        let trimmed = finalText.trimmingCharacters(in: .whitespacesAndNewlines)
        onFinished?(trimmed)
        guard !trimmed.isEmpty else { return }
        copyToClipboardWithToast(trimmed)
    }
}
