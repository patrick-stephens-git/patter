import Foundation
import Observation
import WhisperKit

/// Model variant string matches WhisperKit's fuzzy folder-name search
/// (`*openai*large-v3-v20240930_turbo/*`), which resolves to the
/// `openai_whisper-large-v3-v20240930_turbo` CoreML model on HuggingFace —
/// the current "whisper-large-v3-turbo" the 1-pager requires.
private let modelVariant = "large-v3-v20240930_turbo"
private let modelRepo = "argmaxinc/whisperkit-coreml"

enum ModelPreparationState: Equatable {
    case notStarted
    case downloading(progress: Double)
    case loading
    case ready
    case failed(String)
}

enum TranscriptMerge {
    /// Confirmed segments are locked in; unconfirmed segments are the
    /// engine's current best guess at the trailing, not-yet-confirmed audio.
    /// Falls back to `currentText` (e.g. "Waiting for speech...") when no
    /// segments have been produced yet.
    ///
    /// Takes the raw fields rather than `AudioStreamTranscriber.State`
    /// directly since that type's memberwise init is internal to WhisperKit
    /// and can't be constructed from this module's tests.
    static func liveText(
        confirmedSegments: [TranscriptionSegment],
        unconfirmedSegments: [TranscriptionSegment],
        currentText: String
    ) -> String {
        let combined = (confirmedSegments + unconfirmedSegments)
            .map(\.text)
            .joined()
        return combined.isEmpty ? currentText : combined
    }
}

@Observable
final class TranscriptionService {
    private(set) var preparationState: ModelPreparationState = .notStarted
    private(set) var liveText: String = ""

    private let audioProcessor: any AudioProcessing
    private var whisperKit: WhisperKit?
    private var streamTranscriber: AudioStreamTranscriber?
    private var streamTask: Task<Void, Never>?

    init(audioProcessor: any AudioProcessing) {
        self.audioProcessor = audioProcessor
    }

    /// Downloads (first run only, cached afterward) and loads the model.
    /// Safe to call more than once; subsequent calls are no-ops once ready.
    ///
    /// If the model is already cached on disk from a previous run, this skips
    /// `WhisperKit.download(...)` entirely rather than calling it and letting it
    /// discover the cache is up to date — that call still hits the network every
    /// time (a HuggingFace file-listing request plus a per-file freshness check)
    /// even when nothing new needs to be fetched, which is both an unnecessary
    /// network dependency on every single launch and the actual cause of an
    /// intermittent ~60s hang observed earlier in testing. Checking for the
    /// cached folder ourselves means every launch after the first genuinely
    /// touches no network at all.
    func prepareModel() async {
        guard preparationState == .notStarted else { return }

        // Visible via Console.app (subsystem = bundle id, category "Argmax") for
        // diagnosing slow/failed downloads or CoreML load times without needing
        // to attach a debugger.
        Logging.shared.logLevel = .info

        do {
            let modelFolder: URL
            if let cached = Self.existingCachedModelFolder() {
                modelFolder = cached
            } else {
                preparationState = .downloading(progress: 0)
                modelFolder = try await WhisperKit.download(
                    variant: modelVariant,
                    from: modelRepo
                ) { [weak self] progress in
                    Task { @MainActor [weak self] in
                        self?.preparationState = .downloading(progress: progress.fractionCompleted)
                    }
                }
            }

            preparationState = .loading
            let config = WhisperKitConfig(
                modelFolder: modelFolder.path,
                audioProcessor: audioProcessor,
                load: true,
                download: false
            )
            whisperKit = try await WhisperKit(config)
            preparationState = .ready
        } catch {
            preparationState = .failed(error.localizedDescription)
        }
    }

    /// Retries model preparation from scratch after a failure (e.g. a transient
    /// network hiccup, or file contention from another instance of the app
    /// touching the shared model cache at the same time). Only valid from the
    /// `.failed` state, so it can't interrupt an in-progress download/load.
    func retryPreparingModel() async {
        guard case .failed = preparationState else { return }
        preparationState = .notStarted
        await prepareModel()
    }

    /// Mirrors WhisperKit's own default cache location (`~/Documents/huggingface/models/<repo>`)
    /// and folder-naming (`*<variant>` match, falling back to the `openai_whisper-<variant>`
    /// prefix it uses when a bare variant name is ambiguous) — see `WhisperKit.download(variant:from:)`
    /// in the resolved package source. Returns nil if no matching, non-empty folder exists locally.
    private static func existingCachedModelFolder() -> URL? {
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return nil
        }
        let repoModelsDir = documents
            .appendingPathComponent("huggingface")
            .appendingPathComponent("models")
            .appendingPathComponent(modelRepo)

        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: repoModelsDir,
            includingPropertiesForKeys: nil
        ) else {
            return nil
        }

        guard let match = entries.first(where: { $0.lastPathComponent.contains(modelVariant) }) else {
            return nil
        }

        let isNonEmpty = (try? FileManager.default.contentsOfDirectory(atPath: match.path))?.isEmpty == false
        return isNonEmpty ? match : nil
    }

    func startRecording() throws {
        guard case .ready = preparationState else {
            throw TranscriptionError.modelNotReady
        }
        guard let whisperKit, let tokenizer = whisperKit.tokenizer else {
            throw TranscriptionError.modelNotReady
        }

        liveText = ""
        let transcriber = AudioStreamTranscriber(
            audioEncoder: whisperKit.audioEncoder,
            featureExtractor: whisperKit.featureExtractor,
            segmentSeeker: whisperKit.segmentSeeker,
            textDecoder: whisperKit.textDecoder,
            tokenizer: tokenizer,
            audioProcessor: audioProcessor,
            decodingOptions: DecodingOptions(task: .transcribe, skipSpecialTokens: true),
            silenceThreshold: 0.5,
            // VAD gating skips re-decoding whenever the newest buffer chunk reads as
            // silent, which is exactly what happens on every pause between sentences —
            // so speech spoken right before a pause sat undecoded until either speech
            // resumed or the recording stopped entirely. Disabling it means every
            // buffer tick (~1s) gets decoded regardless of momentary silence, so a
            // pause no longer stalls the live transcript.
            useVAD: false
        ) { [weak self] _, newState in
            let text = TranscriptMerge.liveText(
                confirmedSegments: newState.confirmedSegments,
                unconfirmedSegments: newState.unconfirmedSegments,
                currentText: newState.currentText
            )
            Task { @MainActor [weak self] in
                self?.liveText = text
            }
        }
        streamTranscriber = transcriber
        streamTask = Task {
            try? await transcriber.startStreamTranscription()
        }
    }

    /// Stops the stream and returns the finalized transcript text.
    ///
    /// The live-streaming engine's segment-confirmation logic (`requiredSegmentsForConfirmation`)
    /// is tuned for longer, continuous dictation and can end up with nothing "confirmed" for
    /// short utterances (verified: WhisperKit's own `--stream-simulated` CLI mode produces an
    /// empty result for a ~2s clip that transcribes correctly in one-shot mode). `liveText` during
    /// recording is still driven by the streaming engine for responsive visual feedback, but the
    /// text actually saved/pasted is always a fresh one-shot decode over the complete captured
    /// audio, since that path is the one proven reliable regardless of utterance length.
    func stopRecording() async -> String {
        guard let streamTranscriber, let whisperKit else { return "" }
        await streamTranscriber.stopStreamTranscription()
        await streamTask?.value
        self.streamTranscriber = nil
        self.streamTask = nil
        // Deliberately not clearing liveText here — it stays visible while the
        // final re-decode below runs (which can take a while for a long
        // recording) instead of dropping to the empty "Listening…" placeholder
        // mid-finalization. startRecording() already resets it fresh for the
        // next session, so there's no stale-text risk.

        let samples = Array(audioProcessor.audioSamples)
        guard !samples.isEmpty else { return "" }

        // Whisper's no-speech suppression can be overridden by its own
        // confidence in a segment (see SegmentSeeker's "confidence overrides
        // no speech threshold" logic) — and it's notoriously overconfident
        // hallucinating phrases like "Thank you." on silence/ambient noise
        // (a well-documented artifact of training heavily on YouTube-style
        // content). Decoding the raw buffer as-is would let leading room
        // tone/breathing before the user starts talking get transcribed as a
        // real, confident phrase that no threshold tuning reliably suppresses.
        // Trimming leading silence means the model never sees pure silence to
        // hallucinate on in the first place.
        //
        // Only the leading edge is trimmed, not the trailing edge: the energy
        // VAD used here is an absolute threshold, and a sentence trailing off
        // quieter at the end (very common) can fall under it — cutting to the
        // last "non-silent" chunk risked silently dropping real trailing
        // speech that was captured fine but just got misclassified as
        // silence. Decoding through to the actual end of the buffer avoids
        // losing content; the risk of a trailing hallucination this leaves in
        // place is instead handled as a text-level cleanup below, since that
        // can be undone without ever risking real audio.
        // The VAD below uses a fixed absolute energy threshold, not one
        // adaptive to mic gain/distance/speaking volume — a quiet speaker or
        // a soft utterance can leave every chunk under it even though real,
        // transcribable speech was captured. That must not discard an
        // already-captured recording outright, so a VAD miss only skips the
        // leading-silence trim (decoding the untrimmed buffer instead) rather
        // than bailing out with no result at all.
        let nonSilentChunks = AudioProcessor.calculateNonSilentChunks(in: samples)
        let trimmedSamples: [Float]
        let hadTrailingSilence: Bool
        if let firstChunk = nonSilentChunks.first, let lastChunk = nonSilentChunks.last {
            trimmedSamples = Array(samples[firstChunk.startIndex...])
            // Only trust a trailing hallucination-phrase match when there was
            // an actual stretch of silence after the last real speech for the
            // model to have hallucinated on — otherwise a genuine closing
            // "thank you" said right up against the stop click would get
            // silently deleted too.
            let trailingSilenceSeconds = Double(samples.count - lastChunk.endIndex) / Double(WhisperKit.sampleRate)
            hadTrailingSilence = trailingSilenceSeconds >= TrailingHallucinationFilter.minimumTrailingSilenceSeconds
        } else {
            trimmedSamples = samples
            hadTrailingSilence = true
        }

        do {
            // WhisperKit decodes long audio in ~30s windows, and its default
            // noSpeechThreshold gate drops a window's text entirely (not a
            // trim — the whole window) whenever that window's confidence
            // dips below threshold. Background noise or a quieter stretch
            // can trip this on an earlier window even though real speech was
            // captured, while a clearer later window (e.g. the closing
            // sentence) survives — losing most of a recording but keeping
            // the tail. Disabling it here means every window's decoded text
            // is kept; the leading-silence trim and hallucination filter
            // above/below already handle the silence-related artifacts this
            // gate was meant to catch, without the all-or-nothing risk.
            let results = try await whisperKit.transcribe(
                audioArray: trimmedSamples,
                decodeOptions: DecodingOptions(task: .transcribe, skipSpecialTokens: true, noSpeechThreshold: nil)
            )
            let decodedText = results
                .map(\.text)
                .joined(separator: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let leadingStrippedText = LeadingArtifactFilter.stripping(from: decodedText)
            return TrailingHallucinationFilter.stripping(from: leadingStrippedText, hadTrailingSilence: hadTrailingSilence)
        } catch {
            return ""
        }
    }
}

/// Whisper occasionally opens a transcript with a stray list-marker-style
/// token (most commonly "-") when the decoded audio starts right at voice
/// onset with zero lead-in silence — an artifact of low confidence on the
/// very first token, not real spoken content (nobody dictates by saying a
/// bare dash). Unlike `TrailingHallucinationFilter`, no silence precondition
/// is needed: a leading bare marker token is safe to strip unconditionally.
enum LeadingArtifactFilter {
    private static let markers: Set<String> = ["-", "–", "—", "*", "•"]

    static func stripping(from text: String) -> String {
        guard let firstWord = text.split(separator: " ", maxSplits: 1).first,
              markers.contains(String(firstWord)) else {
            return text
        }
        return text.dropFirst(firstWord.count)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Whisper is well documented to confidently hallucinate a small, fixed set
/// of closing phrases (an artifact of training heavily on YouTube-style
/// content) when it decodes trailing silence/room tone. Isolated as a pure
/// text transform, matching `TranscriptMerge`, so it's directly testable
/// without needing a real `WhisperKit` decode.
enum TrailingHallucinationFilter {
    static let minimumTrailingSilenceSeconds: Double = 0.75

    private static let phrases: Set<String> = [
        "thank you",
        "thanks for watching",
        "thank you for watching",
        "you",
    ]

    /// Strips a trailing hallucinated closing phrase, but only when it forms
    /// the entire final sentence (an exact match, not merely a substring) and
    /// `hadTrailingSilence` confirms the decoder had real silence to
    /// hallucinate on. A sentence like "That's the project, so thank you for
    /// having me" is left untouched either way.
    static func stripping(from text: String, hadTrailingSilence: Bool) -> String {
        guard hadTrailingSilence else { return text }

        let sentenceBodies = text.components(separatedBy: CharacterSet(charactersIn: ".!?"))
        guard let lastSentence = sentenceBodies.last(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            return text
        }

        let normalized = lastSentence.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard phrases.contains(normalized), let range = text.range(of: lastSentence, options: .backwards) else {
            return text
        }

        return text[text.startIndex..<range.lowerBound]
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum TranscriptionError: Error {
    case modelNotReady
}
