
import AppKit
import ApplicationServices
import Carbon
import CoreGraphics

@MainActor
final class QuickPasteService {

    static let shared = QuickPasteService()

    private var previousApplication: NSRunningApplication?

    // Remember the app that was active before ClipVault opened.
    func rememberFrontmostApplication() {
        guard let current = NSWorkspace.shared.frontmostApplication else {
            return
        }

        guard current.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              current.bundleIdentifier != Bundle.main.bundleIdentifier else {
            return
        }

        previousApplication = current

        NSLog(
            "[ClipVault] Remembered target app: %@",
            current.localizedName ?? "Unknown"
        )
    }

    // Copy the selected text and paste it into the previous app.
    func paste(_ text: String, closePopup: @escaping () -> Void) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)

        closePopup()

        guard let target = previousApplication,
              !target.isTerminated else {
            NSLog("[ClipVault] No valid target application.")
            NSSound.beep()
            return
        }

        // Request Accessibility permission if it is not already granted.
        let options = [
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
        ] as CFDictionary

        guard AXIsProcessTrusted() ||
              AXIsProcessTrustedWithOptions(options) else {
            NSLog("[ClipVault] Accessibility permission is required.")
            NSSound.beep()
            return
        }

        _ = target.unhide()

        let activationOptions: NSApplication.ActivationOptions = [
            .activateIgnoringOtherApps
        ]

        let activated = target.activate(options: activationOptions)

        NSLog(
            "[ClipVault] Activating %@: %@",
            target.localizedName ?? "Unknown",
            activated ? "requested" : "not confirmed"
        )

        waitForTargetActivation(target, remainingAttempts: 30)
    }

    // Wait until the previous app becomes active.
    private func waitForTargetActivation(
        _ target: NSRunningApplication,
        remainingAttempts: Int
    ) {
        guard !target.isTerminated else {
            NSLog("[ClipVault] Target app terminated.")
            NSSound.beep()
            return
        }

        if target.isActive {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                [weak self, weak target] in

                guard let self, let target, !target.isTerminated else {
                    return
                }

                self.postCommandV()
            }

            return
        }

        guard remainingAttempts > 0 else {
            NSLog("[ClipVault] Target app activation timed out.")
            NSSound.beep()
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            [weak self, weak target] in

            guard let self, let target else {
                return
            }

            self.waitForTargetActivation(
                target,
                remainingAttempts: remainingAttempts - 1
            )
        }
    }

    // Send Command+V to the active application.
    private func postCommandV() {
        guard AXIsProcessTrusted() else {
            NSLog("[ClipVault] Accessibility permission is unavailable.")
            NSSound.beep()
            return
        }

        guard let source = CGEventSource(stateID: .hidSystemState),
              let keyDown = CGEvent(
                keyboardEventSource: source,
                virtualKey: CGKeyCode(kVK_ANSI_V),
                keyDown: true
              ),
              let keyUp = CGEvent(
                keyboardEventSource: source,
                virtualKey: CGKeyCode(kVK_ANSI_V),
                keyDown: false
              ) else {
            NSLog("[ClipVault] Could not create Command+V events.")
            NSSound.beep()
            return
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand

        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)

        NSLog("[ClipVault] Command+V events posted.")
    }
}
