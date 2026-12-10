import AppKit
import ApplicationServices
import CoreGraphics

@MainActor
final class QuickPasteService {
    static let shared = QuickPasteService()
    private var previousApplication: NSRunningApplication?

    func rememberFrontmostApplication() {
        guard let current = NSWorkspace.shared.frontmostApplication,
              current.bundleIdentifier != Bundle.main.bundleIdentifier else {
            return
        }
        previousApplication = current
    }

    func paste(_ text: String, closePopup: @escaping () -> Void) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        closePopup()

        guard let target = previousApplication else {
            NSSound.beep()
            return
        }

        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        guard AXIsProcessTrusted() || AXIsProcessTrustedWithOptions(options) else {
            NSSound.beep()
            return
        }

        target.activate(options: [.activateIgnoringOtherApps])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            guard AXIsProcessTrusted() else {
                NSSound.beep()
                return
            }
            let source = CGEventSource(stateID: .hidSystemState)
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true)
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
            keyDown?.flags = .maskCommand
            keyUp?.flags = .maskCommand
            keyDown?.post(tap: .cghidEventTap)
            keyUp?.post(tap: .cghidEventTap)
        }
    }
}
