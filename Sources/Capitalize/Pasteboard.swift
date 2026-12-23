import AppKit

/// A full copy of the general pasteboard so the user's clipboard can be put back
/// after we borrow it.
struct PasteboardSnapshot {
    private let items: [[NSPasteboard.PasteboardType: Data]]

    static func take() -> PasteboardSnapshot {
        let items = NSPasteboard.general.pasteboardItems?.map { item -> [NSPasteboard.PasteboardType: Data] in
            var data: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let value = item.data(forType: type) { data[type] = value }
            }
            return data
        } ?? []
        return PasteboardSnapshot(items: items)
    }

    func restore() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        guard !items.isEmpty else { return }
        let restored = items.map { data -> NSPasteboardItem in
            let item = NSPasteboardItem()
            for (type, value) in data { item.setData(value, forType: type) }
            return item
        }
        pasteboard.writeObjects(restored)
    }
}

/// Text read from, or written to, the pasteboard.
struct ClipboardText {
    var plain: String
    /// Rich text, when the source app provided RTF/RTFD.
    var rich: NSAttributedString?
    /// Whether the rich text came as RTFD (may contain images).
    var isRTFD = false
}

enum Pasteboard {
    /// Marks our temporary contents so clipboard managers don't record them.
    /// See http://nspasteboard.org
    private static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    static func read() -> ClipboardText? {
        let pasteboard = NSPasteboard.general
        guard let plain = pasteboard.string(forType: .string), !plain.isEmpty else { return nil }

        if let data = pasteboard.data(forType: .rtfd),
           let rich = NSAttributedString(rtfd: data, documentAttributes: nil) {
            return ClipboardText(plain: plain, rich: rich, isRTFD: true)
        }
        if let data = pasteboard.data(forType: .rtf),
           let rich = NSAttributedString(rtf: data, documentAttributes: nil) {
            return ClipboardText(plain: plain, rich: rich)
        }
        return ClipboardText(plain: plain)
    }

    static func writeTemporary(_ text: ClipboardText) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        var types: [NSPasteboard.PasteboardType] = [.string, transientType]
        let fullRange = NSRange(location: 0, length: text.rich?.length ?? 0)
        let rtf = text.rich?.rtf(from: fullRange, documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
        let rtfd = text.isRTFD ? text.rich?.rtfd(from: fullRange, documentAttributes: [.documentType: NSAttributedString.DocumentType.rtfd]) : nil
        if rtfd != nil { types.insert(.rtfd, at: 0) }
        if rtf != nil { types.insert(.rtf, at: 0) }

        pasteboard.declareTypes(types, owner: nil)
        if let rtfd { pasteboard.setData(rtfd, forType: .rtfd) }
        if let rtf { pasteboard.setData(rtf, forType: .rtf) }
        pasteboard.setString(text.plain, forType: .string)
        pasteboard.setData(Data(), forType: transientType)
    }
}
