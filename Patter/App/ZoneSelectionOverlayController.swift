import AppKit
import SwiftUI

/// Owns the transient, full-screen, click-through window shown while the
/// user drags the overlay pill — dims the screen and previews the 3 snap
/// zones via `ZoneSelectionView`.
@MainActor
final class ZoneSelectionOverlayController {
    private var window: NSWindow?
    private var hostingView: NSHostingView<ZoneSelectionView>?

    func show(on screen: NSScreen, highlighting zone: OverlayZone?) {
        if let window {
            window.setFrame(screen.frame, display: true)
            hostingView?.rootView = ZoneSelectionView(highlightedZone: zone)
            window.orderFrontRegardless()
            return
        }

        let hostingView = NSHostingView(rootView: ZoneSelectionView(highlightedZone: zone))
        let window = NSWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .statusBar
        window.ignoresMouseEvents = true
        window.hasShadow = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.contentView = hostingView
        window.setFrame(screen.frame, display: true)
        window.orderFrontRegardless()

        self.window = window
        self.hostingView = hostingView
    }

    func updateHighlight(_ zone: OverlayZone?) {
        hostingView?.rootView = ZoneSelectionView(highlightedZone: zone)
    }

    func hide() {
        window?.orderOut(nil)
        window = nil
        hostingView = nil
    }
}
