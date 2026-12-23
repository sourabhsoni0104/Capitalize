import Carbon.HIToolbox
import CoreGraphics

/// Posts synthetic key presses to the frontmost app.
enum Keyboard {
    static func tap(_ key: Int, flags: CGEventFlags = []) {
        // A private source keeps the user's physical Caps Lock state out of our events.
        let source = CGEventSource(stateID: .privateState)
        for isDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(key), keyDown: isDown)
            else { continue }
            event.flags = flags
            event.post(tap: .cghidEventTap)
        }
    }

    static func copy() { tap(kVK_ANSI_C, flags: .maskCommand) }
    static func paste() { tap(kVK_ANSI_V, flags: .maskCommand) }

    static func selectLeft(count: Int) {
        for _ in 0..<count {
            tap(kVK_LeftArrow, flags: [.maskShift, .maskSecondaryFn, .maskNumericPad])
        }
    }
}
