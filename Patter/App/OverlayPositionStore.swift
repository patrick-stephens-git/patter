import Foundation

/// Persists which `OverlayZone` the user last dragged the floating pill to,
/// so it reopens in the same spot across launches.
@MainActor
final class OverlayPositionStore {
    private static let zoneKey = "OverlayPanelZone"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var zone: OverlayZone {
        get {
            defaults.string(forKey: Self.zoneKey).flatMap(OverlayZone.init(rawValue:)) ?? .bottomCenter
        }
        set {
            defaults.set(newValue.rawValue, forKey: Self.zoneKey)
        }
    }
}
