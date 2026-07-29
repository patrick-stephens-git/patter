import Testing
import WhisperKit
@testable import Patter

@Suite("TranscriptMerge")
struct TranscriptMergeTests {
    @Test("falls back to currentText when no segments exist yet")
    func fallsBackToCurrentText() {
        let text = TranscriptMerge.liveText(
            confirmedSegments: [],
            unconfirmedSegments: [],
            currentText: "Waiting for speech..."
        )

        #expect(text == "Waiting for speech...")
    }

    @Test("joins confirmed and unconfirmed segment text in order")
    func joinsConfirmedAndUnconfirmedSegments() {
        let text = TranscriptMerge.liveText(
            confirmedSegments: [
                TranscriptionSegment(text: "Hello "),
                TranscriptionSegment(text: "world. "),
            ],
            unconfirmedSegments: [
                TranscriptionSegment(text: "This is a t"),
            ],
            currentText: "This is a t"
        )

        #expect(text == "Hello world. This is a t")
    }
}
