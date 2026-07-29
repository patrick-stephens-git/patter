import SwiftUI

/// Content hosted inside the floating overlay panel: a capsule that's just a
/// mic button at idle, widens to show the live waveform + a stop button while
/// recording, and shrinks to a small spinner while the transcript finalizes.
/// Mirrors `RecordingControlBar`'s phase handling but has no selected
/// transcript / copy state — the overlay only ever starts and stops capture.
///
/// The mic/stop button doubles as a drag handle: a quick click still toggles
/// recording, but click-and-drag reports through `dragCoordinator` so
/// `OverlayPanelController` can move the pill and offer it to be snapped to
/// a different screen edge, Wispr-Flow-style.
struct OverlayControlView: View {
    var recordingController: RecordingController
    var dragCoordinator: OverlayDragCoordinator

    private let buttonDiameter: CGFloat = 34

    var body: some View {
        ZStack {
            Capsule()
                .fill(.regularMaterial)
            content
                .padding(.horizontal, 11)
        }
        .animation(.easeInOut(duration: 0.2), value: recordingController.phase)
    }

    @ViewBuilder
    private var content: some View {
        switch recordingController.phase {
        case .idle:
            DraggableIconButton(
                systemName: "mic.fill",
                tint: AnyShapeStyle(.tint),
                diameter: buttonDiameter,
                isEnabled: recordingController.modelPreparationState == .ready,
                dragCoordinator: dragCoordinator,
                action: recordingController.toggleRecording
            )
            .help(recordHelpText)

        case .recording:
            HStack(spacing: 12) {
                WaveformView(relativeEnergy: recordingController.relativeEnergy)
                DraggableIconButton(
                    systemName: "stop.fill",
                    tint: AnyShapeStyle(Color.red),
                    diameter: buttonDiameter,
                    isEnabled: true,
                    dragCoordinator: dragCoordinator,
                    action: recordingController.toggleRecording
                )
                .help("Stop recording")
            }

        case .finishing:
            ProgressView()
                .controlSize(.small)
        }
    }

    private var recordHelpText: String {
        switch recordingController.modelPreparationState {
        case .notStarted, .downloading, .loading:
            return "Preparing local speech model…"
        case .failed(let message):
            return "Speech model failed to load: \(message)"
        case .ready:
            return "Start recording"
        }
    }
}

/// A circular icon button that also acts as the overlay pill's drag handle.
///
/// This has to stay a real `Button` rather than a bare `Image` with just a
/// `DragGesture`: a `DragGesture` only recognizes (and fires `onChanged`/
/// `onEnded`) once the pointer has moved past `minimumDistance` — a
/// perfectly still click never crosses that threshold, so a plain click
/// would never register at all. `Button` has its own independent tap
/// recognizer that handles a stationary click correctly regardless of any
/// `DragGesture` layered on top, so it's kept as the source of truth for
/// taps; the `simultaneousGesture` below only ever engages once real
/// dragging is happening, and `suppressNextTap` stops that drag's
/// mouse-up from *also* being read as a click on the button underneath it.
private struct DraggableIconButton: View {
    let systemName: String
    let tint: AnyShapeStyle
    let diameter: CGFloat
    let isEnabled: Bool
    let dragCoordinator: OverlayDragCoordinator
    let action: () -> Void

    @State private var suppressNextTap = false

    var body: some View {
        Button {
            guard !suppressNextTap else { return }
            action()
        } label: {
            Image(systemName: systemName)
                .font(.body)
                .foregroundStyle(.white)
                .frame(width: diameter, height: diameter)
                .background(Circle().fill(tint))
                .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .simultaneousGesture(
            DragGesture(minimumDistance: 6)
                .onChanged { _ in
                    suppressNextTap = true
                    dragCoordinator.onDragChanged()
                }
                .onEnded { _ in
                    dragCoordinator.onDragEnded { _ in }
                    // Deferred so this drag's own mouse-up still finds
                    // `suppressNextTap == true` before the flag resets for
                    // the next, independent click.
                    DispatchQueue.main.async {
                        suppressNextTap = false
                    }
                }
        )
    }
}
