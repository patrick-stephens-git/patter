import SwiftUI

struct CopiedToastView: View {
    var body: some View {
        Label("Copied to Clipboard", systemImage: "checkmark.circle.fill")
            .font(.callout.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.black.opacity(0.8), in: Capsule())
            .shadow(radius: 4, y: 2)
    }
}
