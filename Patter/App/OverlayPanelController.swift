import AppKit
import SwiftUI

/// Owns the always-on-top floating pill that hovers over the screen for as
/// long as Patter is running — a Wispr-Flow-style overlay that lets the user
/// start/stop a capture without switching focus to Patter's own window.
/// Built on `NSPanel` (not `NSWindow`) with `.nonactivatingPanel` so clicking
/// it never steals focus from whatever app the user is dictating into.
///
/// The pill can be dragged to one of three `OverlayZone`s (bottom-center,
/// left-center, right-center) so it can be moved away from wherever the
/// user's Dock lives; the choice is persisted via `OverlayPositionStore`.
@MainActor
final class OverlayPanelController {
    private let panel: NSPanel
    private let edgePadding: CGFloat = 12
    private let tapDistanceThreshold: CGFloat = 4

    private let idleSize = NSSize(width: 56, height: 56)
    private let recordingSize = NSSize(width: 220, height: 56)
    private let finishingSize = NSSize(width: 56, height: 56)

    private let positionStore = OverlayPositionStore()
    private let zoneOverlay = ZoneSelectionOverlayController()

    private var dragStartMouseLocation: NSPoint?
    private var dragStartPanelOrigin: NSPoint?

    init(recordingController: RecordingController) {
        let dragCoordinator = OverlayDragCoordinator()
        let hostingView = NSHostingView(
            rootView: OverlayControlView(recordingController: recordingController, dragCoordinator: dragCoordinator)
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

        // Deferred until after every stored property above is set, so these
        // closures are free to capture `self`. See `OverlayDragCoordinator`.
        dragCoordinator.onDragChanged = { [weak self] in self?.dragDidChange() }
        dragCoordinator.onDragEnded = { [weak self] completion in self?.dragDidEnd(completion: completion) }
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

    /// Anchors the pill at its persisted `OverlayZone` as its width changes
    /// between phases.
    private func positionPanel(size: NSSize, animate: Bool) {
        guard let screen = panel.screen ?? NSScreen.main else { return }
        let origin = positionStore.zone.origin(for: size, in: screen.visibleFrame, edgePadding: edgePadding)
        panel.setFrame(NSRect(origin: origin, size: size), display: true, animate: animate)
    }

    // MARK: - Drag to reposition

    /// Called repeatedly while a drag is in progress. Tracks mouse movement
    /// via `NSEvent.mouseLocation` (real screen coordinates) rather than the
    /// SwiftUI gesture's own translation, because that translation is
    /// computed relative to the pill's own window — which this method is
    /// itself moving out from under the cursor, so it can't be trusted to
    /// reflect total movement once the drag is underway.
    private func dragDidChange() {
        guard let screen = panel.screen ?? NSScreen.main else { return }

        if dragStartMouseLocation == nil {
            dragStartMouseLocation = NSEvent.mouseLocation
            dragStartPanelOrigin = panel.frame.origin
            zoneOverlay.show(on: screen, highlighting: nearestZone(to: panel.frame, on: screen))
        }

        guard let startMouse = dragStartMouseLocation, let startOrigin = dragStartPanelOrigin else { return }
        let current = NSEvent.mouseLocation
        let newOrigin = NSPoint(
            x: startOrigin.x + (current.x - startMouse.x),
            y: startOrigin.y + (current.y - startMouse.y)
        )
        panel.setFrameOrigin(newOrigin)
        zoneOverlay.updateHighlight(nearestZone(to: panel.frame, on: screen))
    }

    /// Called once the drag ends. A movement below `tapDistanceThreshold` is
    /// treated as a tap rather than a drag — `completion(true)` tells the
    /// SwiftUI side it's free to run the button's normal tap action.
    private func dragDidEnd(completion: (_ wasTap: Bool) -> Void) {
        defer {
            dragStartMouseLocation = nil
            dragStartPanelOrigin = nil
            zoneOverlay.hide()
        }

        guard let startMouse = dragStartMouseLocation, let screen = panel.screen ?? NSScreen.main else {
            completion(true)
            return
        }

        let current = NSEvent.mouseLocation
        let distance = hypot(current.x - startMouse.x, current.y - startMouse.y)
        let wasTap = distance < tapDistanceThreshold
        if !wasTap {
            positionStore.zone = nearestZone(to: panel.frame, on: screen)
        }
        // Snaps back to the (possibly just-updated) canonical zone position,
        // clearing any drift accumulated while dragging.
        positionPanel(size: panel.frame.size, animate: true)
        completion(wasTap)
    }

    private func nearestZone(to frame: NSRect, on screen: NSScreen) -> OverlayZone {
        let visibleFrame = screen.visibleFrame
        let center = NSPoint(x: frame.midX, y: frame.midY)
        return OverlayZone.allCases.min { lhs, rhs in
            distance(center, zoneCenter(lhs, size: frame.size, in: visibleFrame))
                < distance(center, zoneCenter(rhs, size: frame.size, in: visibleFrame))
        } ?? .bottomCenter
    }

    private func zoneCenter(_ zone: OverlayZone, size: NSSize, in visibleFrame: NSRect) -> NSPoint {
        let origin = zone.origin(for: size, in: visibleFrame, edgePadding: edgePadding)
        return NSPoint(x: origin.x + size.width / 2, y: origin.y + size.height / 2)
    }

    private func distance(_ a: NSPoint, _ b: NSPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }
}
