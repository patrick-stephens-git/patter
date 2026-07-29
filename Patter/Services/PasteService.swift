import AppKit

/// Copies the finalized transcript to the clipboard so the user can paste it
/// wherever they want with ⌘V. No system-wide insertion-point detection or
/// synthetic keystrokes — those turned out to be unreliable across apps, and
/// a plain clipboard copy needs no special permissions at all.
final class PasteService {
    func copyToClipboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
