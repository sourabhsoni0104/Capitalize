import Carbon.HIToolbox
import CoreGraphics
import IOKit
import IOKit.hidsystem

/// Switches Caps Lock off programmatically.
enum CapsLockControl {
    static func turnOff() {
        // 1. The keyboard's lock state: the light, and the case of the next keys typed.
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(kIOHIDSystemClass))
        defer { IOObjectRelease(service) }
        var connect: io_connect_t = 0
        if IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connect) == KERN_SUCCESS {
            IOHIDSetModifierLockState(connect, Int32(kIOHIDCapsLockState), false)
            IOServiceClose(connect)
        }

        // 2. The window server's modifier state, which apps read.
        let source = CGEventSource(stateID: .hidSystemState)
        if let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_CapsLock), keyDown: false) {
            event.type = .flagsChanged
            event.flags = []
            event.post(tap: .cghidEventTap)
        }
    }

    static func isOnInHardware() -> Bool {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(kIOHIDSystemClass))
        defer { IOObjectRelease(service) }
        var connect: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connect) == KERN_SUCCESS
        else { return false }
        defer { IOServiceClose(connect) }
        var state = false
        IOHIDGetModifierLockState(connect, Int32(kIOHIDCapsLockState), &state)
        return state
    }
}
