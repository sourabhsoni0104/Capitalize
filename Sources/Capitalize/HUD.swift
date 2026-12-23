import AppKit

/// A small label that briefly appears above the converted text, e.g. "Title Case".
final class HUD {
    private var panel: NSPanel?
    private var label: NSTextField?
    private var hideWork: DispatchWorkItem?

    /// - Parameter anchor: the text's screen rect in AX coordinates (top-left origin), if known.
    func show(_ text: String, anchor: CGRect?) {
        let panel = self.panel ?? makePanel()
        label?.stringValue = text
        label?.sizeToFit()

        let padding = NSSize(width: 14, height: 7)
        let labelSize = label?.fittingSize ?? .zero
        let size = NSSize(width: ceil(labelSize.width + padding.width * 2), height: ceil(labelSize.height + padding.height * 2))
        label?.frame = NSRect(x: padding.width, y: padding.height, width: labelSize.width, height: labelSize.height)
        panel.setFrame(NSRect(origin: origin(for: size, anchor: anchor), size: size), display: true)

        hideWork?.cancel()
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panel.animator().alphaValue = 1
        }

        let work = DispatchWorkItem { [weak panel] in
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.25
                panel?.animator().alphaValue = 0
            }, completionHandler: { panel?.orderOut(nil) })
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9, execute: work)
    }

    private func origin(for size: NSSize, anchor: CGRect?) -> NSPoint {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        var target: NSRect
        if let anchor {
            // AX → Cocoa coordinates (flip around the primary display).
            target = NSRect(x: anchor.minX, y: primaryHeight - anchor.maxY, width: anchor.width, height: anchor.height)
        } else {
            let mouse = NSEvent.mouseLocation
            target = NSRect(x: mouse.x, y: mouse.y + 12, width: 0, height: 0)
        }

        // Long selections: anchor to the first line rather than the whole block.
        if target.height > 60 {
            target = NSRect(x: target.minX, y: target.maxY - 20, width: min(target.width, 300), height: 20)
        }

        var origin = NSPoint(x: target.midX - size.width / 2, y: target.maxY + 8)
        let screen = NSScreen.screens.first { $0.frame.contains(NSPoint(x: target.midX, y: target.midY)) } ?? NSScreen.main
        if let visible = screen?.visibleFrame {
            if origin.y + size.height > visible.maxY { origin.y = target.minY - size.height - 8 }
            origin.x = min(max(origin.x, visible.minX + 4), visible.maxX - size.width - 4)
            origin.y = min(max(origin.y, visible.minY + 4), visible.maxY - size.height - 4)
        }
        return origin
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let background = NSVisualEffectView()
        background.material = .hudWindow
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 9
        background.layer?.masksToBounds = true
        panel.contentView = background

        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .labelColor
        background.addSubview(label)

        self.panel = panel
        self.label = label
        return panel
    }
}
