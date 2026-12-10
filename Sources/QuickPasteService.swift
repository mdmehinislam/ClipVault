
        _ = target.unhide()

        // Cooperative activation is preferred; use regular activation as a fallback.
        let cooperativeActivation = target.activate(
            from: NSRunningApplication.current,
            options: activationOptions
        )
        let activationRequested = cooperativeActivation || target.activate(options: activationOptions)

        NSLog(
            "[ClipVault] Activation requested for %@: %@",
            target.localizedName ?? "Unknown",
            activationRequested ? "accepted" : "not accepted"
        )

        waitForTargetActivation(target, remainingAttempts: 30)
    }

    private func waitForTargetActivation(
        _ target: NSRunningApplication,
        remainingAttempts: Int
    ) {
        guard !target.isTerminated else {
            NSLog("[ClipVault] Paste cancelled: target app terminated.")
            NSSound.beep()
            return
        }

        if target.isActive {
            // Let the target app finish becoming key before injecting the shortcut.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self, weak target] in
                guard let self, let target else { return }

                guard !target.isTerminated, target.isActive else {
                    self.waitForTargetActivation(target, remainingAttempts: remainingAttempts - 1)
                    return
                }

                self.postCommandV()
            }
            return
        }

        guard remainingAttempts > 0 else {
            NSLog(
                "[ClipVault] Timed out waiting for %@ to become frontmost.",
                target.localizedName ?? "target app"
            )
            NSSound.beep()
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self, weak target] in
            guard let self, let target else { return }
            self.waitForTargetActivation(target, remainingAttempts: remainingAttempts - 1)
        }
    }

    private func postCommandV() {
        guard AXIsProcessTrusted() else {
            NSLog("[ClipVault] Accessibility permission was lost before posting Command+V.")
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
            NSLog("[ClipVault] Could not create Command+V keyboard events.")
            NSSound.beep()
            return
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand

        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)

        // Posting an event does not prove that the target app inserted the text.
        NSLog("[ClipVault] Command+V events posted to the currently active application.")
    }
}
