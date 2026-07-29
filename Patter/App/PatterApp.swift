import SwiftUI
import SwiftData

@main
struct PatterApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let modelContainer = PersistenceController.makeModelContainer()

    init() {
        TranscriptExpiryService.sweepExpiredTranscripts(in: modelContainer.mainContext)
    }

    var body: some Scene {
        WindowGroup {
            MainWindowView(recordingController: appDelegate.recordingController)
                .tint(Color("AccentColor"))
        }
        .modelContainer(modelContainer)
    }
}
