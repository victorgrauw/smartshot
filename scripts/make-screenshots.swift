// Captures de démonstration : les vraies vues de l'app, dessinées hors écran avec des fichiers inventés.
import AppKit
import SmartShotCore
import UniformTypeIdentifiers
import CoreImage

let out = CommandLine.arguments[1]
let appIconPath = CommandLine.arguments[2]
let S: CGFloat = 2

func hex(_ v: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: a)
}
func rr(_ r: NSRect, _ radius: CGFloat) -> NSBezierPath { NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius) }

/// Dessine dans une image de `size` points, à l'échelle `scale`.
func bitmap(_ size: NSSize, scale: CGFloat = S, _ body: (CGContext) -> Void) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    let g = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = g
    body(g.cgContext)
    g.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    return rep
}
func image(_ rep: NSBitmapImageRep) -> NSImage { let i = NSImage(size: rep.size); i.addRepresentation(rep); return i }
func save(_ rep: NSBitmapImageRep, _ name: String) {
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out + "/" + name))
    print(name, rep.pixelsWide, rep.pixelsHigh)
}
func gradient(_ colors: [NSColor], in r: NSRect, angle: CGFloat) { NSGradient(colors: colors)!.draw(in: r, angle: angle) }

// MARK: Fichiers de démonstration

let shot = NSSize(width: 800, height: 500)

func dashboard(_ accent: UInt32) -> NSImage {
    image(bitmap(shot) { _ in
        hex(0xF1F5F9).setFill(); NSRect(origin: .zero, size: shot).fill()
        hex(0x0F172A).setFill(); NSRect(x: 0, y: 0, width: 170, height: 500).fill()
        hex(accent).setFill(); rr(NSRect(x: 24, y: 440, width: 34, height: 34), 9).fill()
        for i in 0..<7 {
            hex(0xFFFFFF, i == 1 ? 0.9 : 0.25).setFill()
            rr(NSRect(x: 24, y: 380 - CGFloat(i) * 38, width: i % 2 == 0 ? 110 : 86, height: 12), 6).fill()
        }
        hex(0x0F172A).setFill(); rr(NSRect(x: 200, y: 446, width: 210, height: 20), 6).fill()
        for i in 0..<3 {
            let r = NSRect(x: 200 + CGFloat(i) * 196, y: 330, width: 180, height: 92)
            NSColor.white.setFill(); rr(r, 14).fill()
            hex(0x94A3B8).setFill(); rr(NSRect(x: r.minX + 16, y: r.maxY - 30, width: 80, height: 9), 4).fill()
            hex(0x0F172A).setFill(); rr(NSRect(x: r.minX + 16, y: r.minY + 20, width: 104, height: 24), 6).fill()
            hex([0x22C55E, accent, 0xF97316][i]).setFill(); rr(NSRect(x: r.maxX - 52, y: r.minY + 22, width: 36, height: 18), 9).fill()
        }
        let chart = NSRect(x: 200, y: 30, width: 572, height: 278)
        NSColor.white.setFill(); rr(chart, 14).fill()
        let heights: [CGFloat] = [70, 110, 90, 150, 128, 190, 160, 212, 176, 228, 150, 204]
        for (i, h) in heights.enumerated() {
            let r = NSRect(x: chart.minX + 28 + CGFloat(i) * 44, y: chart.minY + 26, width: 26, height: h)
            NSGraphicsContext.saveGraphicsState(); rr(r, 7).addClip()
            gradient([hex(accent), hex(accent, 0.45)], in: r, angle: -90)
            NSGraphicsContext.restoreGraphicsState()
        }
    })
}

func editor() -> NSImage {
    image(bitmap(shot) { _ in
        hex(0x1E1E2E).setFill(); NSRect(origin: .zero, size: shot).fill()
        hex(0x181825).setFill(); NSRect(x: 0, y: 462, width: 800, height: 38).fill()
        NSRect(x: 0, y: 0, width: 150, height: 462).fill()
        for (i, c) in [0xFF5F57, 0xFEBC2E, 0x28C840].enumerated() {
            hex(UInt32(c)).setFill(); NSBezierPath(ovalIn: NSRect(x: 16 + CGFloat(i) * 20, y: 475, width: 12, height: 12)).fill()
        }
        for i in 0..<9 { hex(0xCDD6F4, i == 3 ? 0.7 : 0.22).setFill(); rr(NSRect(x: 18 + CGFloat(i % 3) * 8, y: 420 - CGFloat(i) * 30, width: 90 - CGFloat(i % 4) * 10, height: 10), 5).fill() }
        let palette: [UInt32] = [0xCBA6F7, 0x89B4FA, 0xA6E3A1, 0xF9E2AF, 0xF38BA8, 0x94E2D5]
        let lines: [(CGFloat, [CGFloat])] = [(0, [60, 120]), (0, [44, 90, 150]), (1, [70, 50, 110]), (1, [36, 160]), (2, [90, 60, 40]), (2, [120, 80]), (1, [30]),
                                             (0, [20]), (0, [0]), (0, [56, 140, 60]), (1, [80, 100]), (1, [44, 44, 130]), (2, [150, 70]), (1, [30]), (0, [20])]
        for (row, line) in lines.enumerated() {
            var x: CGFloat = 186 + line.0 * 30
            let y = 426 - CGFloat(row) * 27
            hex(0x6C7086).setFill(); rr(NSRect(x: 162, y: y, width: 10, height: 9), 3).fill()
            for (k, w) in line.1.enumerated() where w > 0 {
                hex(palette[(row + k * 2) % palette.count]).setFill(); rr(NSRect(x: x, y: y, width: w, height: 10), 5).fill()
                x += w + 10
            }
        }
    })
}

func landing(_ a: UInt32, _ b: UInt32) -> NSImage {
    image(bitmap(shot) { _ in
        NSColor.white.setFill(); NSRect(origin: .zero, size: shot).fill()
        gradient([hex(a), hex(b)], in: NSRect(x: 0, y: 190, width: 800, height: 310), angle: 35)
        NSColor.white.setFill()
        rr(NSRect(x: 40, y: 456, width: 70, height: 14), 7).fill()
        for i in 0..<4 { NSColor.white.withAlphaComponent(0.7).setFill(); rr(NSRect(x: 500 + CGFloat(i) * 68, y: 458, width: 48, height: 10), 5).fill() }
        NSColor.white.setFill()
        rr(NSRect(x: 150, y: 364, width: 500, height: 34), 10).fill()
        rr(NSRect(x: 220, y: 318, width: 360, height: 34), 10).fill()
        NSColor.white.withAlphaComponent(0.7).setFill(); rr(NSRect(x: 250, y: 284, width: 300, height: 12), 6).fill()
        hex(0x0F172A).setFill(); rr(NSRect(x: 330, y: 226, width: 140, height: 40), 20).fill()
        for i in 0..<3 {
            let r = NSRect(x: 50 + CGFloat(i) * 240, y: 30, width: 220, height: 130)
            hex(0xF1F5F9).setFill(); rr(r, 16).fill()
            hex([a, b, 0x0EA5E9][i]).setFill(); rr(NSRect(x: r.minX + 18, y: r.maxY - 50, width: 34, height: 34), 10).fill()
            hex(0x0F172A).setFill(); rr(NSRect(x: r.minX + 18, y: r.minY + 46, width: 120, height: 12), 6).fill()
            hex(0x94A3B8).setFill(); rr(NSRect(x: r.minX + 18, y: r.minY + 22, width: 170, height: 9), 4).fill()
        }
    })
}

func photo(_ sky: [UInt32], _ hills: [UInt32], size: NSSize = shot) -> NSImage {
    image(bitmap(size) { _ in
        let w = size.width, h = size.height
        gradient(sky.map { hex($0) }, in: NSRect(origin: .zero, size: size), angle: 90)
        NSColor.white.withAlphaComponent(0.25).setFill(); NSBezierPath(ovalIn: NSRect(x: w * 0.60, y: h * 0.50, width: h * 0.34, height: h * 0.34)).fill()
        NSColor.white.withAlphaComponent(0.9).setFill(); NSBezierPath(ovalIn: NSRect(x: w * 0.635, y: h * 0.56, width: h * 0.22, height: h * 0.22)).fill()
        let ridges: [[CGFloat]] = [[0.42, 0.56, 0.44, 0.62, 0.48, 0.58, 0.40], [0.30, 0.38, 0.46, 0.34, 0.42, 0.30, 0.36], [0.16, 0.24, 0.18, 0.28, 0.20, 0.14, 0.22]]
        for (i, ridge) in ridges.enumerated() {
            let p = NSBezierPath(); p.move(to: NSPoint(x: 0, y: 0)); p.line(to: NSPoint(x: 0, y: h * ridge[0]))
            for (k, y) in ridge.enumerated().dropFirst() {
                let x0 = w * CGFloat(k - 1) / CGFloat(ridge.count - 1), x1 = w * CGFloat(k) / CGFloat(ridge.count - 1)
                p.curve(to: NSPoint(x: x1, y: h * y), controlPoint1: NSPoint(x: x0 + (x1 - x0) * 0.5, y: h * ridge[k - 1]), controlPoint2: NSPoint(x: x0 + (x1 - x0) * 0.5, y: h * y))
            }
            p.line(to: NSPoint(x: w, y: 0)); p.close()
            hex(hills[i]).setFill(); p.fill()
        }
    })
}

func chat() -> NSImage {
    image(bitmap(shot) { _ in
        NSColor.white.setFill(); NSRect(origin: .zero, size: shot).fill()
        hex(0xF1F5F9).setFill(); NSRect(x: 0, y: 0, width: 230, height: 500).fill()
        for i in 0..<6 {
            let y = 430 - CGFloat(i) * 68
            if i == 1 { hex(0xE0E7FF).setFill(); rr(NSRect(x: 10, y: y - 12, width: 210, height: 58), 12).fill() }
            hex([0xF97316, 0x6366F1, 0x22C55E, 0xEC4899, 0x0EA5E9, 0xEAB308][i]).setFill(); NSBezierPath(ovalIn: NSRect(x: 22, y: y, width: 34, height: 34)).fill()
            hex(0x0F172A).setFill(); rr(NSRect(x: 68, y: y + 20, width: 90, height: 10), 5).fill()
            hex(0x94A3B8).setFill(); rr(NSRect(x: 68, y: y + 2, width: 130, height: 8), 4).fill()
        }
        let bubbles: [(Bool, CGFloat, CGFloat)] = [(false, 250, 40), (true, 190, 40), (false, 310, 62), (true, 260, 40), (true, 150, 40), (false, 220, 40)]
        var y: CGFloat = 430
        for (mine, w, h) in bubbles {
            let r = NSRect(x: mine ? 770 - w : 260, y: y - h + 30, width: w, height: h)
            hex(mine ? 0x4F46E5 : 0xE2E8F0).setFill(); rr(r, 18).fill()
            hex(mine ? 0xFFFFFF : 0x475569, 0.8).setFill(); rr(NSRect(x: r.minX + 18, y: r.maxY - 24, width: w - 50, height: 9), 4).fill()
            if h > 50 { rr(NSRect(x: r.minX + 18, y: r.maxY - 44, width: w - 110, height: 9), 4).fill() }
            y -= h + 16
        }
        hex(0xF1F5F9).setFill(); rr(NSRect(x: 260, y: 20, width: 510, height: 44), 22).fill()
    })
}

func kanban() -> NSImage {
    image(bitmap(shot) { _ in
        hex(0xFAFAF9).setFill(); NSRect(origin: .zero, size: shot).fill()
        hex(0x1C1917).setFill(); rr(NSRect(x: 36, y: 446, width: 200, height: 22), 7).fill()
        let counts = [3, 4, 2, 3]
        let colors: [UInt32] = [0xF97316, 0x6366F1, 0x0EA5E9, 0x22C55E]
        for c in 0..<4 {
            let col = NSRect(x: 36 + CGFloat(c) * 186, y: 24, width: 170, height: 396)
            hex(0xF0EFEC).setFill(); rr(col, 16).fill()
            hex(colors[c]).setFill(); rr(NSRect(x: col.minX + 14, y: col.maxY - 30, width: 70, height: 12), 6).fill()
            for k in 0..<counts[c] {
                let h: CGFloat = k % 2 == 0 ? 86 : 64
                let card = NSRect(x: col.minX + 12, y: col.maxY - 52 - CGFloat(k) * 98 - h, width: 146, height: h)
                NSColor.white.setFill(); rr(card, 12).fill()
                hex(0x1C1917).setFill(); rr(NSRect(x: card.minX + 12, y: card.maxY - 24, width: 100, height: 10), 5).fill()
                hex(0xA8A29E).setFill(); rr(NSRect(x: card.minX + 12, y: card.maxY - 42, width: 76, height: 8), 4).fill()
                hex(colors[(c + k) % 4], 0.85).setFill(); NSBezierPath(ovalIn: NSRect(x: card.maxX - 30, y: card.minY + 10, width: 18, height: 18)).fill()
            }
        }
    })
}

func swatches() -> NSImage {
    image(bitmap(shot) { _ in
        hex(0x111827).setFill(); NSRect(origin: .zero, size: shot).fill()
        let colors: [UInt32] = [0xFDE68A, 0xFDBA74, 0xF9A8D4, 0xC4B5FD, 0x7DD3FC, 0x5EEAD4]
        for (i, c) in colors.enumerated() {
            let r = NSRect(x: 44 + CGFloat(i) * 120, y: 200, width: 108, height: 240)
            hex(c).setFill(); rr(r, 20).fill()
            hex(0x111827, 0.75).setFill(); rr(NSRect(x: r.minX + 14, y: r.minY + 16, width: 56, height: 9), 4).fill()
        }
        NSColor.white.setFill(); rr(NSRect(x: 44, y: 130, width: 300, height: 30), 9).fill()
        hex(0xFFFFFF, 0.5).setFill(); rr(NSRect(x: 44, y: 92, width: 460, height: 12), 6).fill(); rr(NSRect(x: 44, y: 66, width: 380, height: 12), 6).fill()
    })
}

/// Une facture inventée, en vrai PDF, lue par le même code que l'app.
func invoicePDF() -> URL {
    let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("Facture-2026-031.pdf")
    var box = CGRect(x: 0, y: 0, width: 595, height: 842)
    let ctx = CGContext(url as CFURL, mediaBox: &box, nil)!
    ctx.beginPDFPage(nil)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSColor.white.setFill(); box.fill()
    hex(0x4F46E5).setFill(); rr(NSRect(x: 50, y: 742, width: 46, height: 46), 12).fill()
    func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ weight: NSFont.Weight = .regular, _ color: NSColor = hex(0x0F172A), right: Bool = false) {
        let a = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color])
        a.draw(at: NSPoint(x: right ? x - a.size().width : x, y: y))
    }
    text("Atelier Lumen", 108, 762, 17, .semibold); text("Studio de design", 108, 745, 10, .regular, hex(0x64748B))
    text("FACTURE", 545, 760, 24, .bold, hex(0x0F172A), right: true); text("N° 2026-031 · 15 décembre 2026", 545, 742, 10, .regular, hex(0x64748B), right: true)
    text("Facturé à", 50, 680, 9, .medium, hex(0x64748B)); text("Maison Verdier", 50, 662, 13, .semibold); text("12 rue des Tilleuls, 69002 Lyon", 50, 646, 10, .regular, hex(0x64748B))
    hex(0xF1F5F9).setFill(); rr(NSRect(x: 50, y: 580, width: 495, height: 30), 8).fill()
    text("Désignation", 64, 589, 10, .semibold); text("Qté", 380, 589, 10, .semibold, hex(0x0F172A), right: true); text("Montant", 531, 589, 10, .semibold, hex(0x0F172A), right: true)
    let rows = [("Identité visuelle", "1", "2 400,00 €"), ("Maquettes du site (8 pages)", "8", "3 200,00 €"), ("Illustrations sur mesure", "5", "1 250,00 €"), ("Guide d'utilisation de la marque", "1", "900,00 €")]
    for (i, row) in rows.enumerated() {
        let y = 548 - CGFloat(i) * 34
        text(row.0, 64, y, 11); text(row.1, 380, y, 11, .regular, hex(0x475569), right: true); text(row.2, 531, y, 11, .regular, hex(0x0F172A), right: true)
        hex(0xE2E8F0).setFill(); NSRect(x: 50, y: y - 12, width: 495, height: 1).fill()
    }
    text("Total HT", 420, 380, 11, .regular, hex(0x64748B), right: true); text("7 750,00 €", 531, 380, 11, .regular, hex(0x0F172A), right: true)
    text("TVA 20 %", 420, 358, 11, .regular, hex(0x64748B), right: true); text("1 550,00 €", 531, 358, 11, .regular, hex(0x0F172A), right: true)
    hex(0x4F46E5).setFill(); rr(NSRect(x: 330, y: 312, width: 215, height: 34), 9).fill()
    text("Total TTC", 420, 322, 12, .semibold, .white, right: true); text("9 300,00 €", 531, 322, 12, .bold, .white, right: true)
    text("Merci de votre confiance.", 50, 90, 10, .regular, hex(0x64748B))
    NSGraphicsContext.restoreGraphicsState()
    ctx.endPDFPage(); ctx.closePDF()
    return url
}

func fileIcon(_ ext: String) -> NSImage {
    let icon = NSWorkspace.shared.icon(for: UTType(filenameExtension: ext) ?? .data)
    icon.size = NSSize(width: 256, height: 256)
    return icon
}

/// Première image d'une vidéo, comme Coup d'œil la donne.
func video() -> NSImage {
    let base = photo([0x0F172A, 0x1D4ED8, 0x38BDF8], [0x1E40AF, 0x1E3A8A, 0x0B1030])
    return image(bitmap(shot) { _ in
        base.draw(in: NSRect(origin: .zero, size: shot))
        NSColor.black.withAlphaComponent(0.35).setFill(); NSBezierPath(ovalIn: NSRect(x: 340, y: 190, width: 120, height: 120)).fill()
        let p = NSBezierPath(); p.move(to: NSPoint(x: 385, y: 215)); p.line(to: NSPoint(x: 385, y: 285)); p.line(to: NSPoint(x: 440, y: 250)); p.close()
        NSColor.white.setFill(); p.fill()
    })
}

let folder = URL(fileURLWithPath: "/Demo/Captures")
func item(_ name: String, _ img: NSImage, _ kind: FanItem.Kind = .image) -> FanItem {
    FanItem(url: folder.appendingPathComponent(name), image: img, kind: kind)
}
let pdfURL = invoicePDF()
let pdfCG = Thumbnailer.pdfPage(pdfURL, maxPixel: 1700)!
let pdfImage = NSImage(cgImage: pdfCG, size: NSSize(width: pdfCG.width, height: pdfCG.height))
let sunset = photo([0x7C3AED, 0xF472B6, 0xFDBA74], [0x9D4EDD, 0x5A189A, 0x240046])
let items: [FanItem] = [
    item("Capture d’écran 2026-12-15 à 14.32.08.png", dashboard(0x4F46E5)),
    item("Capture d’écran 2026-12-15 à 14.21.40.png", editor()),
    item("Capture d’écran 2026-12-15 à 11.05.12.png", landing(0x7C3AED, 0xEC4899)),
    item("Capture d’écran 2026-12-15 à 10.48.31.png", chat()),
    item("Facture-2026-031.pdf", pdfImage, .document),
    item("coucher-de-soleil.jpg", sunset),
    item("tableau-des-taches.png", kanban()),
    item("Capture d’écran 2026-12-14 à 18.02.55.png", dashboard(0x0EA5E9)),
    item("palette-couleurs-v2.png", swatches()),
    item("demo-produit.mov", video(), .document),
    item("maquette-accueil-v3.png", landing(0x0EA5E9, 0x22C55E)),
    item("lac-au-matin.jpg", photo([0x0EA5E9, 0x7DD3FC, 0xFEF3C7], [0x38BDF8, 0x0369A1, 0x0C4A6E])),
    item("polices-du-projet.dmg", fileIcon("dmg"), .icon),
    item("Capture d’écran 2026-12-14 à 09.15.03.png", editor()),
    item("archive-projet.zip", fileIcon("zip"), .icon),
    item("Présentation-décembre.key", fileIcon("key"), .icon),
    item("Capture d’écran 2026-12-13 à 16.40.22.png", chat()),
    item("foret-en-automne.jpg", photo([0xF97316, 0xFDBA74, 0xFEF9C3], [0xEA580C, 0x9A3412, 0x431407])),
]

// MARK: Décor

func wallpaper(_ size: NSSize, scale: CGFloat = S) -> NSBitmapImageRep {
    bitmap(size, scale: scale) { ctx in
        gradient([hex(0x1E1B4B), hex(0x4C1D95), hex(0xBE185D), hex(0xFB923C)], in: NSRect(origin: .zero, size: size), angle: 28)
        func blob(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: NSColor) {
            let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [c.cgColor, c.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
            ctx.drawRadialGradient(g, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [])
        }
        blob(size.width * 0.18, size.height * 0.85, size.width * 0.45, hex(0x38BDF8, 0.55))
        blob(size.width * 0.75, size.height * 0.2, size.width * 0.4, hex(0xFDE047, 0.35))
        blob(size.width * 0.55, size.height * 0.75, size.width * 0.35, hex(0x818CF8, 0.45))
    }
}

/// Une scène : un fond, puis des panneaux posés dessus avec le flou et l'ombre du vrai panneau.
final class Scene {
    let size: NSSize
    let back: NSBitmapImageRep
    let blurred: NSImage
    var draws: [() -> Void] = []

    init(_ size: NSSize) {
        self.size = size
        back = wallpaper(size)
        let ci = CIImage(bitmapImageRep: back)!
        let blur = ci.clampedToExtent().applyingGaussianBlur(sigma: 60).cropped(to: ci.extent)
        let rep = NSBitmapImageRep(ciImage: blur); rep.size = size
        blurred = NSImage(size: size); blurred.addRepresentation(rep)
    }

    /// Fond de panneau : le décor flouté et assombri, comme le matériau du vrai panneau.
    func glass(_ frame: NSRect, radius: CGFloat) {
        let shadow = NSShadow(); shadow.shadowColor = NSColor.black.withAlphaComponent(0.45); shadow.shadowBlurRadius = 34; shadow.shadowOffset = NSSize(width: 0, height: -14)
        NSGraphicsContext.saveGraphicsState(); shadow.set(); NSColor.black.withAlphaComponent(0.5).setFill(); rr(frame, radius).fill(); NSGraphicsContext.restoreGraphicsState()
        NSGraphicsContext.saveGraphicsState()
        rr(frame, radius).addClip()
        blurred.draw(in: NSRect(origin: .zero, size: size))
        hex(0x1C1C22, 0.62).setFill(); frame.fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    func place(_ view: NSView, at origin: NSPoint, radius: CGFloat = StripLayout.cornerRadius) {
        draws.append { [self] in
            glass(NSRect(origin: origin, size: view.frame.size), radius: radius)
            let t = NSAffineTransform(); t.translateX(by: origin.x, yBy: origin.y)
            NSGraphicsContext.saveGraphicsState(); t.concat()
            NSAppearance(named: .vibrantDark)!.performAsCurrentDrawingAppearance { view.draw(view.bounds) }
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    func render(_ name: String) {
        save(bitmap(size) { [self] _ in
            back.draw(in: NSRect(origin: .zero, size: size))
            draws.forEach { $0() }
        }, name)
    }
}

func move(_ view: NSView, to point: NSPoint) {
    let e = NSEvent.mouseEvent(with: .mouseMoved, location: point, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 0, clickCount: 0, pressure: 0)!
    view.mouseMoved(with: e)
}
func type(_ view: NSView, _ text: String) {
    for ch in text {
        let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
                                 characters: String(ch), charactersIgnoringModifiers: String(ch), isARepeat: false, keyCode: 0)!
        view.keyDown(with: e)
    }
}

let appIcon = NSImage(contentsOfFile: appIconPath)!
func tint(_ name: String) -> IconLibrary.Tint { IconLibrary.tints.first { $0.name == name }! }

func strip(_ list: [FanItem], cards: Int, height: CGFloat?, title: String = "Captures", icon: NSImage = appIcon) -> StripView {
    let v = StripView(frame: .zero)
    v.title = title; v.icon = icon
    v.contentWidth = 240
    v.setItems(list, cards: cards, viewHeight: height)
    return v
}

func dock(_ scene: Scene, icons: [NSImage], centerX: CGFloat) -> [NSRect] {
    let side: CGFloat = 54, gap: CGFloat = 10, pad: CGFloat = 9
    let width = CGFloat(icons.count) * side + CGFloat(icons.count - 1) * gap + pad * 2
    let frame = NSRect(x: centerX - width / 2, y: 8, width: width, height: side + pad * 2)
    let rects = icons.indices.map { NSRect(x: frame.minX + pad + CGFloat($0) * (side + gap), y: frame.minY + pad, width: side, height: side) }
    scene.draws.append {
        NSGraphicsContext.saveGraphicsState(); rr(frame, 22).addClip()
        scene.blurred.draw(in: NSRect(origin: .zero, size: scene.size))
        NSColor.white.withAlphaComponent(0.22).setFill(); frame.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSColor.white.withAlphaComponent(0.3).setStroke(); let o = rr(frame.insetBy(dx: 0.5, dy: 0.5), 22); o.lineWidth = 1; o.stroke()
        for (i, icon) in icons.enumerated() { icon.draw(in: rects[i].insetBy(dx: -5, dy: -5)) }
    }
    return rects
}

// MARK: 1. Vue d'ensemble

do {
    let size = NSSize(width: 1440, height: 900)
    let scene = Scene(size)
    let icons = [IconLibrary.image(symbol: "arrow.down.circle.fill", tint: tint("Vert")), IconLibrary.image(symbol: "doc.text.fill", tint: tint("Orange")),
                 appIcon, IconLibrary.image(symbol: "paintpalette.fill", tint: tint("Rose")), IconLibrary.image(symbol: "briefcase.fill", tint: tint("Gris"))]
    let rects = dock(scene, icons: icons, centerX: 1010)
    let panel = strip(items, cards: 3, height: 640)
    panel.pinned = [items[4].url, items[5].url]
    let origin = NSPoint(x: rects[2].midX - panel.frame.width / 2, y: 92)
    move(panel, to: NSPoint(x: 120, y: panel.layout.cardFrame(0).midY))
    scene.place(panel, at: origin)

    // L'aperçu au survol, à côté du panneau, placé par le même calcul que l'app.
    let preview = PreviewView(frame: .zero)
    let panelFrame = NSRect(origin: origin, size: panel.frame.size)
    let visible = NSRect(x: 0, y: 84, width: size.width, height: size.height - 110)
    let frame = PreviewPlacement.frame(natural: shot, panel: panelFrame, visible: visible, alignY: origin.y + panel.layout.cardFrame(0).midY,
                                       upscale: false, chrome: PreviewView.chrome, minWidth: PreviewView.minWidth)!
    preview.frame = NSRect(origin: .zero, size: frame.size)
    preview.image = items[0].image; preview.title = items[0].url.lastPathComponent
    scene.place(preview, at: frame.origin)

    // La colonne des épingles, au bord droit.
    let shelf = ShelfView(frame: .zero)
    shelf.items = [(items[4].url, items[4].image), (items[5].url, items[5].image), (items[8].url, items[8].image)]
    shelf.frame = NSRect(x: 0, y: 0, width: ShelfView.width, height: ShelfView.height(count: 3))
    scene.place(shelf, at: NSPoint(x: size.width - ShelfView.width - 14, y: 560), radius: 16)
    scene.render("apercu.png")
}

// MARK: 2. Liste, recherche, nouveau fichier

do {
    let size = NSSize(width: 1280, height: 760)
    let scene = Scene(size)
    let list = strip(items, cards: 2, height: 560)
    list.showsNames = false
    list.pinned = [items[4].url]
    move(list, to: NSPoint(x: 120, y: list.layout.rowFrame(6).midY))
    scene.place(list, at: NSPoint(x: 90, y: (size.height - list.frame.height) / 2))

    let search = strip(items, cards: 2, height: 560)
    search.onSearch = { [unowned search] q in search.setItems(items.filter { FileLister.matches($0.url.lastPathComponent, query: q) }, cards: 2, viewHeight: 560) }
    type(search, "capture 12-15")
    scene.place(search, at: NSPoint(x: (size.width - search.frame.width) / 2, y: (size.height - list.frame.height) / 2 + (list.frame.height - search.frame.height)))

    let instant = strip([items[0]], cards: 1, height: nil)
    instant.showsFolderButton = false
    instant.showsInstantButtons = true
    instant.setItems([items[0]], cards: 1)
    move(instant, to: NSPoint(x: instant.layout.copyButtonFrame.midX, y: instant.layout.copyButtonFrame.midY))
    scene.place(instant, at: NSPoint(x: size.width - instant.frame.width - 90, y: (size.height - list.frame.height) / 2))
    scene.render("panneaux.png")
}

// MARK: 3. Aperçu d'un PDF

do {
    let size = NSSize(width: 1280, height: 860)
    let scene = Scene(size)
    let panel = strip(Array(items[4...]) + Array(items[..<4]), cards: 3, height: 600, title: "Documents", icon: IconLibrary.image(symbol: "doc.text.fill", tint: tint("Orange")))
    move(panel, to: NSPoint(x: 120, y: panel.layout.cardFrame(0).midY))
    let origin = NSPoint(x: 900, y: 70)
    scene.place(panel, at: origin)
    let preview = PreviewView(frame: .zero)
    let frame = PreviewPlacement.frame(natural: NSSize(width: 595, height: 842), panel: NSRect(origin: origin, size: panel.frame.size),
                                       visible: NSRect(x: 0, y: 30, width: size.width, height: size.height - 60), alignY: 300,
                                       upscale: true, chrome: PreviewView.chrome, minWidth: PreviewView.minWidth)!
    preview.frame = NSRect(origin: .zero, size: frame.size)
    preview.image = pdfImage; preview.title = "Facture-2026-031.pdf"
    scene.place(preview, at: frame.origin)
    scene.render("pdf.png")
}

// MARK: 4. Bibliothèque d'icônes

do {
    let all = IconLibrary.groups.flatMap { $0.symbols }
    let cols = 13, cell: CGFloat = 92
    let rows = all.count / cols
    let size = NSSize(width: CGFloat(cols) * cell + 60, height: CGFloat(rows) * cell + 60)
    save(bitmap(size) { _ in
        wallpaper(size, scale: 1).draw(in: NSRect(origin: .zero, size: size))
        NSColor.black.withAlphaComponent(0.25).setFill(); NSRect(origin: .zero, size: size).fill()
        for i in 0..<(rows * cols) {
            let t = IconLibrary.tints[(i % cols + i / cols) % IconLibrary.tints.count]
            IconLibrary.image(symbol: all[i], tint: t).draw(in: NSRect(x: 30 + CGFloat(i % cols) * cell, y: size.height - 30 - CGFloat(i / cols + 1) * cell, width: cell, height: cell))
        }
    }, "icones.png")
}
