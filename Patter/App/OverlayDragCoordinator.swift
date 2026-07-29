import Foundation

/// Bridges drag gestures recognized in SwiftUI (`OverlayControlView`) to the
/// AppKit-side `OverlayPanelController`, which owns the `NSPanel` and does
/// the actual window-moving/snapping.
///
/// This indirection exists so `OverlayPanelController` can wire itself up as
/// the callback target *after* it finishes initializing — capturing `self`
/// directly in a closure passed into the SwiftUI view during `init` would
/// otherwise run into Swift's "self used before all properties initialized"
/// restriction.
@MainActor
final class OverlayDragCoordinator {
    var onDragChanged: () -> Void = {}
    var onDragEnded: (_ completion: (_ wasTap: Bool) -> Void) -> Void = { completion in completion(true) }
}
