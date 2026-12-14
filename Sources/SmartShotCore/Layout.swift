import CoreGraphics
import Foundation

/// Ce qui se trouve sous la souris dans le panneau.
public enum StripHit: Equatable {
    case card(Int)
    case folderButton
}

/// Géométrie du panneau : un en-tête, puis une rangée droite de cartes, la plus récente à gauche.
/// Origine en bas à gauche.
public struct StripLayout: Equatable {
    public static let padding: CGFloat = 14
    public static let card = CGSize(width: 176, height: 116)
    public static let spacing: CGFloat = 10
    public static let headerHeight: CGFloat = 24
    public static let headerGap: CGFloat = 10
    public static let captionHeight: CGFloat = 20
    public static let folderButtonWidth: CGFloat = 176
    public static let cornerRadius: CGFloat = 22
    public static let maxFiles = 10

    public let count: Int
    /// Une ligne de nom sous chaque carte.
    public let captions: Bool
    /// Bouton « Ouvrir dans le Finder » dans l'en-tête.
    public let folderButton: Bool

    public init(count: Int, captions: Bool, folderButton: Bool) {
        self.count = max(0, count)
        self.captions = captions
        self.folderButton = folderButton
    }

    private var cardsWidth: CGFloat {
        CGFloat(max(count, 1)) * Self.card.width + CGFloat(max(count, 1) - 1) * Self.spacing
    }

    private var cardsY: CGFloat { Self.padding + (captions ? Self.captionHeight : 0) }

    public var size: CGSize {
        // Avec le bouton, l'en-tête a besoin d'une largeur minimale pour le titre et le bouton.
        let content = folderButton ? max(cardsWidth, 330) : cardsWidth
        return CGSize(width: content + Self.padding * 2,
                      height: cardsY + Self.card.height + Self.headerGap + Self.headerHeight + Self.padding)
    }

    public func cardFrame(_ index: Int) -> CGRect {
        CGRect(x: Self.padding + CGFloat(index) * (Self.card.width + Self.spacing), y: cardsY,
               width: Self.card.width, height: Self.card.height)
    }

    public func captionFrame(_ index: Int) -> CGRect {
        let card = cardFrame(index)
        return CGRect(x: card.minX, y: Self.padding - 4, width: card.width, height: Self.captionHeight)
    }

    public var headerFrame: CGRect {
        CGRect(x: Self.padding, y: cardsY + Self.card.height + Self.headerGap,
               width: size.width - Self.padding * 2, height: Self.headerHeight)
    }

    public var folderButtonFrame: CGRect {
        let header = headerFrame
        return CGRect(x: header.maxX - Self.folderButtonWidth, y: header.minY,
                      width: Self.folderButtonWidth, height: header.height)
    }

    public func hit(at point: CGPoint) -> StripHit? {
        if folderButton, folderButtonFrame.contains(point) { return .folderButton }
        for index in 0..<count where cardFrame(index).contains(point) { return .card(index) }
        return nil
    }

    /// Nombre de fichiers affichables sur un écran de cette largeur.
    public static func filesFitting(screenWidth: CGFloat) -> Int {
        let usable = screenWidth * 0.9 - padding * 2 + spacing
        return max(3, min(maxFiles, Int(usable / (card.width + spacing))))
    }

    /// Coin bas gauche du panneau : centré sur l'ancrage, borné pour rester dans l'écran.
    public func origin(anchor: CGPoint, screen: CGRect) -> CGPoint {
        let x = max(screen.minX + 8, min(anchor.x - size.width / 2, screen.maxX - size.width - 8))
        return CGPoint(x: x, y: anchor.y)
    }
}

public enum Geometry {
    /// Rectangle d'une image ajustée dans une boîte, proportions gardées, centrée.
    public static func fitted(_ image: CGSize, in box: CGRect, upscale: Bool = true) -> CGRect {
        guard image.width > 0, image.height > 0 else { return box }
        var scale = min(box.width / image.width, box.height / image.height)
        if !upscale { scale = min(1, scale) }
        let size = CGSize(width: image.width * scale, height: image.height * scale)
        return CGRect(x: box.midX - size.width / 2, y: box.midY - size.height / 2,
                      width: size.width, height: size.height)
    }
}

/// Où poser le bas du panneau quand on clique sur l'icône du Dock.
public enum DockAnchor {
    /// Hauteur de la bande du Dock pour une taille d'icône donnée.
    public static func band(tileSize: CGFloat) -> CGFloat { max(tileSize, 32) + 24 }

    /// La souris est sur l'icône qu'on vient de cliquer : on s'ancre sur son abscisse.
    /// Si elle n'est pas dans la bande du Dock (ouverture par un autre chemin), on reprend
    /// le dernier ancrage connu sur cet écran, sinon le milieu de l'écran.
    public static func resolve(mouse: CGPoint, screen: CGRect, tileSize: CGFloat, last: CGPoint?) -> CGPoint {
        let band = band(tileSize: tileSize)
        let y = screen.minY + band
        if mouse.y < y + 20, mouse.x >= screen.minX, mouse.x <= screen.maxX {
            return CGPoint(x: mouse.x, y: y)
        }
        if let last = last, screen.contains(last) { return CGPoint(x: last.x, y: y) }
        return CGPoint(x: screen.midX, y: y)
    }
}

/// Où afficher l'aperçu en grand : au-dessus du panneau, centré sur lui.
public enum PreviewPlacement {
    public static let margin: CGFloat = 24
    public static let gap: CGFloat = 16

    /// `natural` : taille réelle de l'image en points. Renvoie nil si la place manque.
    public static func frame(natural: CGSize, panel: CGRect, visible: CGRect) -> CGRect? {
        let inner = visible.insetBy(dx: margin, dy: 0)
        let area = CGRect(x: inner.minX, y: panel.maxY + gap, width: inner.width,
                          height: visible.maxY - margin - panel.maxY - gap)
        guard area.width >= 160, area.height >= 160 else { return nil }
        var frame = Geometry.fitted(natural, in: area, upscale: false)
        // Centré sur le panneau plutôt que sur l'écran, sans sortir de l'écran.
        frame.origin.x = max(area.minX, min(panel.midX - frame.width / 2, area.maxX - frame.width))
        return frame.integral
    }
}
