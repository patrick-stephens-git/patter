import SwiftUI

/// Drawn full-screen while the user is dragging the overlay pill: dims the
/// screen and shows placeholders for the 3 spots the pill can snap to,
/// highlighting whichever one is currently closest to the pill.
struct ZoneSelectionView: View {
    var highlightedZone: OverlayZone?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black.opacity(0.35)
                zonePlaceholder(.leftCenter, in: proxy.size)
                zonePlaceholder(.rightCenter, in: proxy.size)
                zonePlaceholder(.bottomCenter, in: proxy.size)
            }
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.15), value: highlightedZone)
    }

    @ViewBuilder
    private func zonePlaceholder(_ zone: OverlayZone, in size: CGSize) -> some View {
        let isHighlighted = highlightedZone == zone
        RoundedRectangle(cornerRadius: 28)
            .fill(isHighlighted ? Color.accentColor.opacity(0.35) : Color.white.opacity(0.10))
            .overlay(
                RoundedRectangle(cornerRadius: 28)
                    .strokeBorder(
                        isHighlighted ? Color.accentColor : Color.white.opacity(0.35),
                        lineWidth: isHighlighted ? 3 : 1.5
                    )
            )
            .frame(width: placeholderWidth(for: zone), height: placeholderHeight(for: zone))
            .scaleEffect(isHighlighted ? 1.05 : 1.0)
            .position(placeholderCenter(for: zone, in: size))
    }

    private func placeholderCenter(for zone: OverlayZone, in size: CGSize) -> CGPoint {
        let edgePadding: CGFloat = 70
        switch zone {
        case .bottomCenter:
            return CGPoint(x: size.width / 2, y: size.height - edgePadding)
        case .leftCenter:
            return CGPoint(x: edgePadding, y: size.height / 2)
        case .rightCenter:
            return CGPoint(x: size.width - edgePadding, y: size.height / 2)
        }
    }

    private func placeholderWidth(for zone: OverlayZone) -> CGFloat {
        zone == .bottomCenter ? 180 : 100
    }

    private func placeholderHeight(for zone: OverlayZone) -> CGFloat {
        zone == .bottomCenter ? 100 : 180
    }
}
