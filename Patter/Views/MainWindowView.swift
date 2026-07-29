import SwiftUI
import SwiftData

struct MainWindowView: View {
    @Environment(\.modelContext) private var modelContext
    var recordingController: RecordingController
    @State private var selectedTranscript: Transcript?

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $selectedTranscript)
        } detail: {
            VStack(spacing: 0) {
                if recordingController.micPermissionDenied {
                    PermissionDeniedBanner(
                        title: "Microphone Access Needed",
                        message: "Grant microphone access in System Settings so Patter can capture your speech.",
                        openSettings: PermissionsService.openMicrophoneSettings
                    )
                }
                TranscriptDetailView(recordingController: recordingController, selectedTranscript: selectedTranscript)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                RecordingControlBar(recordingController: recordingController, selectedTranscript: selectedTranscript)
            }
        }
        .frame(minWidth: 640, idealWidth: 800, minHeight: 360, idealHeight: 480, maxHeight: 700)
        .overlay(alignment: .bottom) {
            if recordingController.showCopiedToast {
                CopiedToastView()
                    .padding(.bottom, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: recordingController.showCopiedToast)
        .onAppear {
            recordingController.onFinished = { text in
                let transcript = Transcript(text: text)
                modelContext.insert(transcript)
                try? modelContext.save()
                selectedTranscript = transcript
            }
        }
    }
}
