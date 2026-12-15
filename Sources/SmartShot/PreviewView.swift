import AppKit
import SmartShotCore

/// Le contenu de l'aperçu au survol : l'image (ou l'icône du fichier), et son nom en dessous,
/// dans le même cadre que le panneau.
final class PreviewView: NSView {
    static let padding: CGFloat = 12
    static let titleHeight: CGFloat = 26
    /// Place prise par le cadre et le nom autour de l'image.
    static let chrome = CGSize(width: padding * 2, height: padding * 2 + titleHeight)
    /// Largeur minimale, pour que le nom reste lisible sous une image étroite.
    static let minWidth: CGFloat = 240

    var image: NSImage? { didSet { needsDisplay = true } }
    var title = "" { didSet { needsDisplay = true } }
    /// Une icône se dessine telle quelle, sans coins rognés.
    var isIcon = false { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        // Même voile et même bordure que le panneau.
        let radius = StripLayout.cornerRadius
        NSColor.black.withAlphaComponent(0.3).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        NSColor.white.withAlphaComponent(0.18).setStroke()
        let outline = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: radius, yRadius: radius)
        outline.lineWidth = 1
        outline.stroke()

        let area = NSRect(x: Self.padding, y: Self.padding + Self.titleHeight,
                          width: bounds.width - Self.padding * 2,
                          height: bounds.height - Self.padding * 2 - Self.titleHeight)
        if let image = image, area.width > 0, area.height > 0 {
            let rect = Geometry.fitted(image.size, in: area)
            NSGraphicsContext.saveGraphicsState()
            if !isIcon { NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10).addClip() }
            image.draw(in: rect)
            NSGraphicsContext.restoreGraphicsState()
        }

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byTruncatingMiddle
        let text = NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: NSColor.white,
            .paragraphStyle: paragraph,
        ])
        let height = text.size().height
        text.draw(in: NSRect(x: Self.padding, y: Self.padding + (Self.titleHeight - 6 - height) / 2,
                             width: bounds.width - Self.padding * 2, height: height))
    }
}
