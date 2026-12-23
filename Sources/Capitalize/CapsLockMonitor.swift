import AppKit
import Carbon.HIToolbox

/// Watches Caps Lock system-wide and reports every toggle, numbered within a
/// burst of quick presses (1 = single press, 2 = double press, …).
final class CapsLockMonitor {
    struct Press {
        /// Position within the burst of quick presses, starting at 1.
        let count: Int
        /// Caps Lock state after this press.
        let capsLockOn: Bool
        /// Identifies the burst, so later presses can reuse the first press's original text.
        let burst: Int
    }

    /// Called on the main thread for every Caps Lock toggle.
    var onPress: ((Press) -> Void)?

    private var monitor: Any?
    private var lastState = CapsLockMonitor.capsLockIsOn()
    private var lastPressTime: TimeInterval = 0
    private var count = 0
    private var burst = 0

    func start() {
        guard monitor == nil else { return }
        lastState = Self.capsLockIsOn()
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.handle(event)
        }
    }

    /// Records a state change we made ourselves, so it isn't mistaken for a press.
    func noteState(_ on: Bool) {
        lastState = on
    }

    private func handle(_ event: NSEvent) {
        guard event.keyCode == UInt16(kVK_CapsLock) else { return }

        // Some keyboards send an event on both press and release; only count real toggles.
        let isOn = event.modifierFlags.contains(.capsLock)
        guard isOn != lastState else { return }
        lastState = isOn

        let now = ProcessInfo.processInfo.systemUptime
        if now - lastPressTime <= Settings.shared.pressWindow {
            count += 1
        } else {
            count = 1
            burst += 1
        }
        lastPressTime = now

        log.debug("Caps Lock \(isOn ? "on" : "off", privacy: .public), press \(self.count) of burst \(self.burst)")
        onPress?(Press(count: count, capsLockOn: isOn, burst: burst))
    }

    static func capsLockIsOn() -> Bool {
        CGEventSource.flagsState(.combinedSessionState).contains(.maskAlphaShift)
    }
}
