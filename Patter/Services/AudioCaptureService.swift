import WhisperKit
import Observation

/// Thin wrapper around WhisperKit's own `AudioProcessor`, shared with
/// `TranscriptionService` so both the waveform view and the streaming
/// transcriber read from the same live audio engine instance.
///
/// `AudioProcessor` is a plain (non-Observable) class — it updates its own
/// `relativeEnergy` internally as audio streams in, but SwiftUI has no way
/// to know that happened, so a view reading it directly only ever redraws
/// when something unrelated (like the live transcript text) happens to
/// trigger a re-render, not continuously. This polls the real source on a
/// fast timer into a genuinely `@Observable`-tracked property so the
/// waveform actually animates live while recording.
@Observable
final class AudioCaptureService {
    let audioProcessor = AudioProcessor()
    private(set) var relativeEnergy: [Float] = []
    private var pollingTask: Task<Void, Never>?

    static func requestMicrophonePermission() async -> Bool {
        await AudioProcessor.requestRecordPermission()
    }

    func startPollingEnergy() {
        stopPollingEnergy()
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.relativeEnergy = self.audioProcessor.relativeEnergy
                try? await Task.sleep(nanoseconds: 80_000_000)
            }
        }
    }

    func stopPollingEnergy() {
        pollingTask?.cancel()
        pollingTask = nil
        relativeEnergy = []
    }
}
