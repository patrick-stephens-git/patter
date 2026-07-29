import Foundation
import SwiftData

enum TranscriptExpiryService {
    static let retentionPeriod: TimeInterval = 30 * 24 * 60 * 60

    static func sweepExpiredTranscripts(in context: ModelContext, now: Date = .now) {
        let cutoff = now.addingTimeInterval(-retentionPeriod)
        let predicate = #Predicate<Transcript> { $0.createdAt < cutoff }
        let descriptor = FetchDescriptor<Transcript>(predicate: predicate)

        guard let expired = try? context.fetch(descriptor) else { return }
        for transcript in expired {
            context.delete(transcript)
        }
        try? context.save()
    }
}
