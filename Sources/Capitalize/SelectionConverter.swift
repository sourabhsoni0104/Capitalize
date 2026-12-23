import AppKit
import CapitalizeCore
import Carbon.HIToolbox

/// Reads the current selection in the frontmost app, converts its case, pastes it
/// back, and re-selects it so the user can keep pressing.
final class SelectionConverter {
    enum Request {
        case press(CapsLockMonitor.Press)
        case format(CaseFormat)
    }

    struct Result {
        let format: CaseFormat
        let request: Request
        /// Where the converted text is on screen (AX coordinates), if known.
        let bounds: CGRect?
    }

    /// Called on the main thread after a selection was converted.
    var onConverted: ((Result) -> Void)?

    private let queue = DispatchQueue(label: "Capitalize.SelectionConverter")

    // Main thread only.
    private var isBusy = false
    private var pending: Request?

    /// The first press of a burst saves the original text; later presses in the same
    /// burst convert from it, so "NASA" survives UPPERCASE → Title Case. Queue only.
    private struct Burst {
        let id: Int
        let original: ClipboardText
        var current: String
    }
    private var burst: Burst?

    /// The user's clipboard, to put back once the conversion has finished. Queue only.
    private var pendingRestore: PasteboardSnapshot?

    /// Longest selection we'll re-select with Shift+Left when Accessibility can't do it.
    private let maxKeyboardReselect = 1_000

    func submit(_ request: Request) {
        if isBusy {
            // Presses that arrive mid-conversion run right after it; only the latest matters.
            pending = request
            return
        }
        guard shouldHandle() else { return }

        isBusy = true
        queue.async { [weak self] in
            guard let self else { return }
            let result = self.perform(request)
            if let result {
                DispatchQueue.main.async { self.onConverted?(result) }
            }
            if let snapshot = self.pendingRestore {
                self.pendingRestore = nil
                usleep(150_000) // some apps read the pasteboard lazily
                snapshot.restore()
            }
            DispatchQueue.main.async {
                self.isBusy = false
                if let next = self.pending {
                    self.pending = nil
                    self.submit(next)
                }
            }
        }
    }

    private func shouldHandle() -> Bool {
        let settings = Settings.shared
        guard settings.isEnabled else { return false }
        // Never touch password fields.
        guard !IsSecureEventInputEnabled() else {
            log.info("Skipped: secure input is on")
            return false
        }
        let front = NSWorkspace.shared.frontmostApplication
        guard front?.processIdentifier != getpid() else { return false }
        guard !settings.isExcluded(front?.bundleIdentifier) else {
            log.info("Skipped: \(front?.localizedName ?? "?", privacy: .public) is excluded")
            return false
        }
        return true
    }

    // MARK: - Conversion (runs on `queue`)

    private func perform(_ request: Request) -> Result? {
        let settings = Settings.shared
        let snapshot = PasteboardSnapshot.take()
        var clipboardTouched = false
        defer { if clipboardTouched { pendingRestore = snapshot } }

        let element = Accessibility.focusedElement()
        let range = element.flatMap(Accessibility.selectedRange)
        let appName = NSWorkspace.shared.frontmostApplication?.localizedName ?? "?"

        // What are we converting?
        let source: ClipboardText
        let currentText: String
        if case .press(let press) = request, press.count > 1, let burst, burst.id == press.burst {
            source = burst.original
            currentText = burst.current
        } else {
            guard let captured = capture(element: element, settings: settings, clipboardTouched: &clipboardTouched) else {
                burst = nil
                return nil
            }
            source = captured
            currentText = captured.plain
        }

        // Into what?
        let format: CaseFormat
        switch request {
        case .format(let chosen):
            format = chosen
        case .press(let press):
            guard let chosen = formatForPress(count: press.count, capsLockOn: press.capsLockOn,
                                              mode: settings.capsLockMode, selection: source.plain,
                                              cycle: settings.cycle)
            else { return nil }
            format = chosen
        }
        log.info("\(format.displayName, privacy: .public) in \(appName, privacy: .public) (\(source.plain.count) chars, \(source.rich == nil ? "plain" : "rich", privacy: .public))")

        let converter = CaseConverter(smart: settings.smartCase)
        var output = ClipboardText(plain: converter.convert(source.plain, to: format))
        if settings.preserveFormatting, format.preservesStructure, let rich = source.rich {
            output.rich = converter.convert(rich, to: format)
            output.isRTFD = source.isRTFD
        }

        if case .press(let press) = request {
            burst = Burst(id: press.burst, original: source, current: output.plain)
        } else {
            burst = nil
        }

        guard output.plain != currentText else {
            return Result(format: format, request: request, bounds: range.flatMap { r in element.flatMap { Accessibility.bounds(of: r, in: $0) } })
        }

        clipboardTouched = true
        Pasteboard.writeTemporary(output)
        Keyboard.paste()
        usleep(150_000) // let the target app process the paste

        let length = output.rich?.length ?? (output.plain as NSString).length
        let newRange = reselect(length: length, characterCount: output.plain.count, element: element, range: range)
        let bounds = newRange.flatMap { r in element.flatMap { Accessibility.bounds(of: r, in: $0) } }
        return Result(format: format, request: request, bounds: bounds)
    }

    /// Reads the selection. Returns nil when nothing is selected.
    private func capture(element: AXUIElement?, settings: Settings, clipboardTouched: inout Bool) -> ClipboardText? {
        let axText = element.flatMap(Accessibility.selectedText)

        if let axText, axText.isEmpty {
            log.info("Nothing selected (AX)")
            return nil
        }
        // Plain text from Accessibility is enough unless we want to keep formatting.
        if let axText, !settings.preserveFormatting {
            return ClipboardText(plain: axText)
        }
        if axText == nil && !settings.clipboardFallback {
            log.info("App doesn't expose its selection and clipboard fallback is off")
            return nil
        }

        clipboardTouched = true
        let copied = copySelection()

        if let axText {
            // Only trust the copy if it's exactly what Accessibility says is selected.
            if let copied, Self.normalizeNewlines(copied.plain) == Self.normalizeNewlines(axText) {
                return copied
            }
            return ClipboardText(plain: axText)
        }
        if copied == nil { log.info("Nothing selected (clipboard)") }
        return copied
    }

    /// Sends ⌘C and returns what it copied, or nil if nothing was selected.
    private func copySelection() -> ClipboardText? {
        let pasteboard = NSPasteboard.general
        let before = pasteboard.changeCount
        Keyboard.copy()

        let deadline = Date().addingTimeInterval(0.3)
        while pasteboard.changeCount == before && Date() < deadline {
            usleep(10_000)
        }
        guard pasteboard.changeCount != before else { return nil }

        // VS Code copies the whole line when nothing is selected; don't treat that as a selection.
        if let editorData = pasteboard.string(forType: NSPasteboard.PasteboardType("vscode-editor-data")),
           editorData.contains("\"isFromEmptySelection\":true") {
            return nil
        }
        return Pasteboard.read()
    }

    /// Re-selects the pasted text. Returns its range when Accessibility could do it.
    private func reselect(length: Int, characterCount: Int, element: AXUIElement?, range: CFRange?) -> CFRange? {
        if let element, let range {
            let newRange = CFRange(location: range.location, length: length)
            if Accessibility.setSelectedRange(newRange, of: element),
               Accessibility.selectedRange(of: element)?.length == length {
                return newRange
            }
        }
        if characterCount <= maxKeyboardReselect {
            Keyboard.selectLeft(count: characterCount)
        }
        return nil
    }

    private static func normalizeNewlines(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    }
}
