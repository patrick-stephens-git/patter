import AppKit

/// The set of screen-edge docking spots the floating overlay pill can snap
/// to. Lets the user move the pill away from wherever their Dock lives.
enum OverlayZone: String, CaseIterable {
    case bottomCenter
    case leftCenter
    case rightCenter

    /// The panel origin for this zone given the pill's current size and the
    /// screen's Dock/menu-bar-excluded `visibleFrame`.
    func origin(for size: NSSize, in visibleFrame: NSRect, edgePadding: CGFloat) -> NSPoint {
        switch self {
        case .bottomCenter:
            NSPoint(x: visibleFrame.midX - size.width / 2, y: visibleFrame.minY + edgePadding)
        case .leftCenter:
            NSPoint(x: visibleFrame.minX + edgePadding, y: visibleFrame.midY - size.height / 2)
        case .rightCenter:
            NSPoint(x: visibleFrame.maxX - edgePadding - size.width, y: visibleFrame.midY - size.height / 2)
        }
    }
}
