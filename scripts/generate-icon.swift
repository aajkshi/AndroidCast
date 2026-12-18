import AppKit
import Foundation

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: swift generate-icon.swift <output_png_path>\n", stderr)
    exit(1)
}
let outputPath = args[1]
let size: CGFloat = 1024

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(size),
    pixelsHigh: Int(size),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

NSGraphicsContext.saveGraphicsState()
let ctx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = ctx
let cg = ctx.cgContext
cg.setAllowsAntialiasing(true)
cg.setShouldAntialias(true)

// 1. Apple macOS Squircle Background with Rich Deep Indigo -> Sapphire -> Teal Mesh Look
let inset: CGFloat = 72
let bgRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
let bgPath = NSBezierPath(roundedRect: bgRect, xRadius: 214, yRadius: 214)

// Outer ambient shadow
NSGraphicsContext.saveGraphicsState()
let outerShadow = NSShadow()
outerShadow.shadowColor = NSColor(calibratedRed: 0.02, green: 0.08, blue: 0.22, alpha: 0.45)
outerShadow.shadowOffset = NSSize(width: 0, height: -20)
outerShadow.shadowBlurRadius = 36
outerShadow.set()
NSColor.black.setFill()
bgPath.fill()
NSGraphicsContext.restoreGraphicsState()

// Clip to squircle
NSGraphicsContext.saveGraphicsState()
bgPath.addClip()

let baseGradient = NSGradient(colorsAndLocations:
    (NSColor(calibratedRed: 0.05, green: 0.14, blue: 0.42, alpha: 1.0), 0.0),
    (NSColor(calibratedRed: 0.07, green: 0.36, blue: 0.88, alpha: 1.0), 0.52),
    (NSColor(calibratedRed: 0.04, green: 0.74, blue: 0.68, alpha: 1.0), 1.0)
)!
baseGradient.draw(in: bgRect, angle: -42)

// Soft luminous radial glow top-left
if let glow = NSGradient(
    starting: NSColor(calibratedRed: 0.42, green: 0.78, blue: 1.0, alpha: 0.36),
    ending: NSColor(calibratedRed: 0.42, green: 0.78, blue: 1.0, alpha: 0.0)
) {
    glow.draw(fromCenter: CGPoint(x: 240, y: 820), radius: 0, toCenter: CGPoint(x: 240, y: 820), radius: 460, options: [])
}

// Soft emerald glow bottom-right
if let glow2 = NSGradient(
    starting: NSColor(calibratedRed: 0.12, green: 0.96, blue: 0.76, alpha: 0.34),
    ending: NSColor(calibratedRed: 0.12, green: 0.96, blue: 0.76, alpha: 0.0)
) {
    glow2.draw(fromCenter: CGPoint(x: 820, y: 220), radius: 0, toCenter: CGPoint(x: 820, y: 220), radius: 380, options: [])
}

// Inner glass rim highlight
NSColor.white.withAlphaComponent(0.28).setStroke()
let rimPath = NSBezierPath(roundedRect: bgRect.insetBy(dx: 5, dy: 5), xRadius: 209, yRadius: 209)
rimPath.lineWidth = 8
rimPath.stroke()

// 2. Frosted Glass Mac Display (left-center)
let macRect = CGRect(x: 175, y: 345, width: 515, height: 365)
NSGraphicsContext.saveGraphicsState()
let macShadow = NSShadow()
macShadow.shadowColor = NSColor(calibratedRed: 0.01, green: 0.06, blue: 0.18, alpha: 0.36)
macShadow.shadowOffset = NSSize(width: 0, height: -18)
macShadow.shadowBlurRadius = 32
macShadow.set()

let macBezel = NSBezierPath(roundedRect: macRect, xRadius: 42, yRadius: 42)
let macFill = NSGradient(
    starting: NSColor(calibratedRed: 0.98, green: 0.99, blue: 1.0, alpha: 0.30),
    ending: NSColor(calibratedRed: 0.85, green: 0.94, blue: 1.0, alpha: 0.14)
)!
macFill.draw(in: macBezel, angle: -55)
NSGraphicsContext.restoreGraphicsState()

NSColor.white.withAlphaComponent(0.75).setStroke()
macBezel.lineWidth = 10
macBezel.stroke()

// Mac inner dark glass screen
let macInner = macRect.insetBy(dx: 20, dy: 20)
let macInnerPath = NSBezierPath(roundedRect: macInner, xRadius: 26, yRadius: 26)
let macScreenGrad = NSGradient(
    starting: NSColor(calibratedRed: 0.06, green: 0.12, blue: 0.26, alpha: 0.82),
    ending: NSColor(calibratedRed: 0.09, green: 0.24, blue: 0.44, alpha: 0.72)
)!
macScreenGrad.draw(in: macInnerPath, angle: -45)

// Mac stand (sleek silver-white pill)
let standNeck = NSBezierPath(roundedRect: CGRect(x: 406, y: 274, width: 52, height: 74), xRadius: 12, yRadius: 12)
NSColor.white.withAlphaComponent(0.88).setFill()
standNeck.fill()

let standBase = NSBezierPath(roundedRect: CGRect(x: 325, y: 256, width: 214, height: 26), xRadius: 13, yRadius: 13)
NSColor.white.withAlphaComponent(0.95).setFill()
standBase.fill()

// Glowing Cast Signal Arcs inside Mac screen
let arcColors: [NSColor] = [
    NSColor(calibratedRed: 0.32, green: 0.96, blue: 0.80, alpha: 0.98),
    NSColor(calibratedRed: 0.48, green: 0.92, blue: 1.0, alpha: 0.82),
    NSColor(calibratedRed: 0.70, green: 0.92, blue: 1.0, alpha: 0.60)
]
let origin = CGPoint(x: 268, y: 428)
// Dot at origin
let dot = NSBezierPath(ovalIn: CGRect(x: origin.x - 16, y: origin.y - 16, width: 32, height: 32))
arcColors[0].setFill()
dot.fill()

for (i, col) in arcColors.enumerated() {
    let r = CGFloat(66 + i * 48)
    let arc = NSBezierPath()
    arc.appendArc(withCenter: origin, radius: r, startAngle: 6, endAngle: 84)
    col.setStroke()
    arc.lineWidth = 20
    arc.lineCapStyle = .round
    arc.stroke()
}

// 3. Elevated 3D Android Phone Card (front-right)
let phoneRect = CGRect(x: 565, y: 205, width: 270, height: 505)
NSGraphicsContext.saveGraphicsState()
let phoneShadow = NSShadow()
phoneShadow.shadowColor = NSColor(calibratedRed: 0.01, green: 0.04, blue: 0.14, alpha: 0.48)
phoneShadow.shadowOffset = NSSize(width: -8, height: -22)
phoneShadow.shadowBlurRadius = 40
phoneShadow.set()
let phoneBody = NSBezierPath(roundedRect: phoneRect, xRadius: 52, yRadius: 52)
let phoneBodyGrad = NSGradient(
    starting: NSColor(calibratedRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
    ending: NSColor(calibratedRed: 0.88, green: 0.93, blue: 0.98, alpha: 1.0)
)!
phoneBodyGrad.draw(in: phoneBody, angle: -70)
NSGraphicsContext.restoreGraphicsState()

// Phone inner AMOLED screen
let pScreen = phoneRect.insetBy(dx: 22, dy: 34)
let pScreenPath = NSBezierPath(roundedRect: pScreen, xRadius: 34, yRadius: 34)
let pScreenGrad = NSGradient(
    starting: NSColor(calibratedRed: 0.06, green: 0.11, blue: 0.24, alpha: 1.0),
    ending: NSColor(calibratedRed: 0.07, green: 0.28, blue: 0.45, alpha: 1.0)
)!
pScreenGrad.draw(in: pScreenPath, angle: -65)

// Dynamic island / camera punch-hole
let camDot = NSBezierPath(ovalIn: CGRect(x: phoneRect.midX - 11, y: pScreen.maxY - 30, width: 22, height: 22))
NSColor(calibratedWhite: 0.03, alpha: 0.9).setFill()
camDot.fill()

// Glowing control circle + play/control glyph inside phone
let badgeRect = CGRect(x: phoneRect.midX - 64, y: phoneRect.midY - 64, width: 128, height: 128)
let badgePath = NSBezierPath(ovalIn: badgeRect)
let badgeGrad = NSGradient(
    starting: NSColor(calibratedRed: 0.12, green: 0.88, blue: 0.72, alpha: 1.0),
    ending: NSColor(calibratedRed: 0.12, green: 0.52, blue: 0.98, alpha: 1.0)
)!
badgeGrad.draw(in: badgePath, angle: -45)

// Crisp white rounded play icon
let tri = NSBezierPath()
let cx = phoneRect.midX + 6
let cy = phoneRect.midY
tri.move(to: CGPoint(x: cx - 24, y: cy + 30))
tri.line(to: CGPoint(x: cx - 24, y: cy - 30))
tri.line(to: CGPoint(x: cx + 30, y: cy))
tri.close()
NSColor.white.setFill()
tri.fill()

// Subtle home gesture bar
let homeBar = NSBezierPath(roundedRect: CGRect(x: phoneRect.midX - 44, y: pScreen.minY + 14, width: 88, height: 9), xRadius: 4.5, yRadius: 4.5)
NSColor.white.withAlphaComponent(0.55).setFill()
homeBar.fill()

NSGraphicsContext.restoreGraphicsState() // end clip
NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode PNG\n", stderr)
    exit(1)
}
try png.write(to: URL(fileURLWithPath: outputPath))
print("Generated premium icon PNG at \(outputPath)")
