// Renders the Capitalize app icon: a keycap with "Aa" and a lit Caps Lock LED.
// Usage: swift scripts/make-icon.swift <output.png>   (1024×1024)
import AppKit

let size: CGFloat = 1024
let output = CommandLine.arguments.dropFirst().first ?? "icon.png"

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

// MARK: Tile (Apple icon grid: 824pt body, centred, ~185pt corner radius)
let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)

ctx.saveGState()
let tileShadow = NSShadow()
tileShadow.shadowColor = color(0x000000, 0.35)
tileShadow.shadowOffset = NSSize(width: 0, height: -12)
tileShadow.shadowBlurRadius = 28
tileShadow.set()
color(0x3A2FD0).setFill()
tilePath.fill()
ctx.restoreGState()

ctx.saveGState()
tilePath.addClip()
NSGradient(colors: [color(0x6D6BFF), color(0x4B3FE6), color(0x2B1C9E)],
           atLocations: [0, 0.5, 1], colorSpace: .sRGB)!
    .draw(in: tile, angle: -90)
// soft top highlight
NSGradient(colors: [color(0xFFFFFF, 0.22), color(0xFFFFFF, 0)])!
    .draw(in: NSRect(x: tile.minX, y: tile.midY, width: tile.width, height: tile.height / 2), angle: -90)
ctx.restoreGState()

// MARK: Keycap
let capOuter = NSRect(x: 252, y: 236, width: 520, height: 540)
let capRadius: CGFloat = 96

// base (the key's side wall) with drop shadow
ctx.saveGState()
let capShadow = NSShadow()
capShadow.shadowColor = color(0x120A55, 0.55)
capShadow.shadowOffset = NSSize(width: 0, height: -26)
capShadow.shadowBlurRadius = 44
capShadow.set()
color(0xC9CCE0).setFill()
NSBezierPath(roundedRect: capOuter, xRadius: capRadius, yRadius: capRadius).fill()
ctx.restoreGState()

NSGradient(colors: [color(0xD9DCEB), color(0xAEB2CC)])!
    .draw(in: NSBezierPath(roundedRect: capOuter, xRadius: capRadius, yRadius: capRadius), angle: -90)

// top surface, inset and raised
let capTop = NSRect(x: capOuter.minX + 30, y: capOuter.minY + 58,
                    width: capOuter.width - 60, height: capOuter.height - 82)
let capTopPath = NSBezierPath(roundedRect: capTop, xRadius: 74, yRadius: 74)
NSGradient(colors: [color(0xFFFFFF), color(0xEEF0F8)])!.draw(in: capTopPath, angle: -90)
color(0xFFFFFF, 0.9).setStroke()
capTopPath.lineWidth = 3
capTopPath.stroke()

// MARK: Caps Lock LED (top-left of the key, like a real keyboard)
let led = NSRect(x: capTop.minX + 52, y: capTop.maxY - 52 - 46, width: 46, height: 46)
ctx.saveGState()
let glow = NSShadow()
glow.shadowColor = color(0x2EE86A, 0.95)
glow.shadowOffset = .zero
glow.shadowBlurRadius = 30
glow.set()
color(0x2EE86A).setFill()
NSBezierPath(ovalIn: led).fill()
ctx.restoreGState()
NSGradient(colors: [color(0xB8FFCE), color(0x22D45C)])!
    .draw(in: NSBezierPath(ovalIn: led), relativeCenterPosition: NSPoint(x: -0.3, y: 0.35))

// MARK: "Aa" legend
func roundedFont(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
    return NSFont(descriptor: descriptor, size: size) ?? base
}
let legend = NSMutableAttributedString()
legend.append(NSAttributedString(string: "A", attributes: [
    .font: roundedFont(300, .heavy), .foregroundColor: color(0x2B1C9E)]))
legend.append(NSAttributedString(string: "a", attributes: [
    .font: roundedFont(236, .bold), .foregroundColor: color(0x6D6BFF)]))
legend.addAttribute(.kern, value: -6, range: NSRange(location: 0, length: 1))
let legendSize = legend.size()
legend.draw(at: NSPoint(x: capTop.midX - legendSize.width / 2,
                        y: capTop.midY - legendSize.height / 2 - 26))

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")
