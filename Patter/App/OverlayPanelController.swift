import AppKit
import SwiftUI

/// Owns the always-on-top floating pill that hovers bottom-center of the
/// screen for as long as Patter is running — a Wispr-Flow-style overlay that
/// lets the user start/stop a capture without switching focus to Patter's
/// own window. Built on `NSPanel` (not `NSWindow`) with `.nonactivatingPanel`
/// so clicking it never steals focus from whatever app the user is dictating
/// into.
@MainActor
final class OverlayPanelController {
    private let panel: NSPanel
    private let bottomPadding: CGFloat = 12

    private let idleSize = NSSize(width: 56, height: 56)
    private let recordingSize = NSSize(width: 220, height: 56)
    private let finishingSize = NSSize(width: 56, height: 56)

    init(recordingController: RecordingController) {
        let hostingView = NSHostingView(
            rootView: OverlayControlView(recordingController: recordingController)
                .tint(Color("AccentColor"))
        )

        panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: idleSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.contentView = hostingView
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        // `.floating` sits below the Dock's own window level, so on a
        // bottom-edge Dock (where both share the same screen real estate)
        // the Dock draws over the pill. `.statusBar` — the level system
        // menu-bar items use — reliably renders above the Dock regardless
        // of which screen edge it's docked to.
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false

        positionPanel(size: idleSize, animate: false)

        recordingController.onPhaseChange = { [weak self] phase in
            self?.resize(for: phase)
        }
    }

    func show() {
        panel.orderFrontRegardless()
    }

    private func size(for phase: RecordingPhase) -> NSSize {
        switch phase {
        case .idle: idleSize
        case .recording: recordingSize
        case .finishing: finishingSize
        }
    }

    private func resize(for phase: RecordingPhase) {
        positionPanel(size: size(for: phase), animate: true)
    }

    /// Keeps the pill horizontally centered and anchored just above the
    /// Dock's reserved space as its width changes between phases.
    private func positionPanel(size: NSSize, animate: Bool) {
        guard let screen = panel.screen ?? NSScreen.main else { return }
        let visibleFrame = screen.visibleFrame
        let origin = NSPoint(
            x: visibleFrame.midX - size.width / 2,
            y: visibleFrame.minY + bottomPadding
        )
        let frame = NSRect(origin: origin, size: size)
        panel.setFrame(frame, display: true, animate: animate)
    }
}
