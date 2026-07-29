import Testing
import SwiftData
import Foundation
@testable import Patter

@Suite("TranscriptExpiryService")
struct TranscriptExpiryServiceTests {
    private func makeContext() -> ModelContext {
        let schema = Schema([Transcript.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [configuration])
        return ModelContext(container)
    }

    @Test("deletes transcripts older than 30 days")
    func deletesExpiredTranscripts() throws {
        let context = makeContext()
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        let expired = Transcript(text: "old", createdAt: now.addingTimeInterval(-31 * 24 * 60 * 60))
        let fresh = Transcript(text: "new", createdAt: now.addingTimeInterval(-1 * 24 * 60 * 60))
        context.insert(expired)
        context.insert(fresh)
        try context.save()

        TranscriptExpiryService.sweepExpiredTranscripts(in: context, now: now)

        let remaining = try context.fetch(FetchDescriptor<Transcript>())
        #expect(remaining.count == 1)
        #expect(remaining.first?.text == "new")
    }

    @Test("keeps a transcript exactly at the boundary")
    func keepsBoundaryTranscript() throws {
        let context = makeContext()
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        let atBoundary = Transcript(text: "boundary", createdAt: now.addingTimeInterval(-30 * 24 * 60 * 60))
        context.insert(atBoundary)
        try context.save()

        TranscriptExpiryService.sweepExpiredTranscripts(in: context, now: now)

        let remaining = try context.fetch(FetchDescriptor<Transcript>())
        #expect(remaining.count == 1)
    }
}
