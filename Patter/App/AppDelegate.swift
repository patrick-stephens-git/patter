import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let recordingController = RecordingController()
    private var overlayPanelController: OverlayPanelController?

    private var isRecordingSessionActive: Bool {
        recordingController.phase == .recording
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let overlayPanelController = OverlayPanelController(recordingController: recordingController)
        overlayPanelController.show()
        self.overlayPanelController = overlayPanelController
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard isRecordingSessionActive else { return .terminateNow }

        let alert = NSAlert()
        alert.messageText = "Recording in progress"
        alert.informativeText = "Stop the current capture before quitting so your transcript is finalized and saved."
        alert.addButton(withTitle: "Cancel")
        alert.alertStyle = .warning
        alert.runModal()
        return .terminateCancel
    }
}
