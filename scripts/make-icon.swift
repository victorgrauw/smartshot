// Dessine l'icône de l'app (1024 × 1024) : trois captures en éventail sur un fond bleu.
// Usage : swift scripts/make-icon.swift sortie.png
import AppKit

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

let size = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
let space = CGColorSpace(name: CGColorSpace.sRGB)!

// Fond : carré arrondi aux proportions des icônes macOS, dégradé du bleu au violet.
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
ctx.saveGState()
ctx.addPath(CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil))
ctx.clip()
let background = CGGradient(colorsSpace: space, colors: [rgb(0x38BDF8), rgb(0x4F46E5)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(background, start: CGPoint(x: 100, y: 924), end: CGPoint(x: 924, y: 100), options: [])
ctx.restoreGState()

// Une capture : carte blanche avec un petit paysage.
func card(angle: CGFloat, dx: CGFloat, dy: CGFloat, sky: UInt32, hill: UInt32) {
    ctx.saveGState()
    // Les cartes pivotent autour d'un point situé sous l'icône, comme un éventail qu'on ouvre.
    ctx.translateBy(x: 512 + dx, y: 250 + dy)
    ctx.rotate(by: angle * .pi / 180)
    let rect = CGRect(x: -190, y: 90, width: 380, height: 270)
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: rgb(0x0B1030, 0.45))
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 30, cornerHeight: 30, transform: nil))
    ctx.setFillColor(rgb(0xFFFFFF))
    ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    let inner = rect.insetBy(dx: 22, dy: 22)
    ctx.addPath(CGPath(roundedRect: inner, cornerWidth: 14, cornerHeight: 14, transform: nil))
    ctx.clip()
    ctx.setFillColor(rgb(sky))
    ctx.fill(inner)
    ctx.setFillColor(rgb(0xFFFFFF, 0.9))
    ctx.fillEllipse(in: CGRect(x: inner.maxX - 110, y: inner.maxY - 100, width: 62, height: 62))
    ctx.setFillColor(rgb(hill))
    ctx.move(to: CGPoint(x: inner.minX, y: inner.minY))
    ctx.addLine(to: CGPoint(x: inner.minX + 120, y: inner.minY + 130))
    ctx.addLine(to: CGPoint(x: inner.minX + 200, y: inner.minY + 60))
    ctx.addLine(to: CGPoint(x: inner.minX + 270, y: inner.minY + 110))
    ctx.addLine(to: CGPoint(x: inner.maxX, y: inner.minY + 20))
    ctx.addLine(to: CGPoint(x: inner.maxX, y: inner.minY))
    ctx.closePath()
    ctx.fillPath()
    ctx.restoreGState()
}

card(angle: 24, dx: -30, dy: 60, sky: 0xC7D2FE, hill: 0x6366F1)
card(angle: 2, dx: 0, dy: 110, sky: 0xBAE6FD, hill: 0x0EA5E9)
card(angle: -20, dx: 30, dy: 60, sky: 0xFDE68A, hill: 0xF97316)

let data = rep.representation(using: .png, properties: [:])!
try! data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
