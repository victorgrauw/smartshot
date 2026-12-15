import CoreGraphics
import Foundation

/// Ce qui se trouve sous la souris dans le panneau. Cartes et lignes portent l'indice du fichier
/// (0 = le plus récent).
public enum StripHit: Equatable {
    case card(Int)
    case row(Int)
    case folderButton
    case settingsButton
}

/// Géométrie du panneau, de bas en haut : les cartes des fichiers les plus récents (la plus récente
/// en bas, près du Dock), puis la liste des fichiers suivants (une ligne chacun, les plus anciens
/// en haut, qui défile), puis l'en-tête. Origine en bas à gauche.
public struct StripLayout: Equatable {
    public static let padding: CGFloat = 14
    public static let spacing: CGFloat = 10
    public static let headerHeight: CGFloat = 24
    public static let headerGap: CGFloat = 10
    public static let captionHeight: CGFloat = 18
    public static let cornerRadius: CGFloat = 22
    public static let rowHeight: CGFloat = 22
    /// Largeur minimale du contenu quand la liste est là, pour que les noms restent lisibles.
    public static let listMinWidth: CGFloat = 240
    /// Espace entre les cartes et la liste.
    public static let listGap: CGFloat = 10
    /// Plafond du nombre de cartes.
    public static let maxFiles = 15
    /// Nombre de cartes par défaut ; les fichiers suivants vont dans la liste.
    public static let defaultCards = 5
    /// Nombre de fichiers gardés en tout (cartes et liste).
    public static let maxListed = 60
    /// Tailles de carte proposées dans les réglages : petite, moyenne, grande.
    public static let cardSizes = [CGSize(width: 132, height: 88), CGSize(width: 176, height: 116),
                                   CGSize(width: 248, height: 162)]

    /// Nombre de cartes.
    public let count: Int
    /// Nombre de fichiers dans la liste, au-dessus des cartes.
    public let listCount: Int
    /// Nombre de lignes de la liste visibles à la fois.
    public let rows: Int
    public let card: CGSize
    /// Une ligne de nom sous chaque carte.
    public let captions: Bool
    /// Boutons « Ouvrir dans le Finder » et « Réglages » dans l'en-tête.
    public let folderButton: Bool

    public init(count: Int, listCount: Int = 0, rows: Int = 0, card: CGSize = StripLayout.cardSizes[1],
                captions: Bool, folderButton: Bool) {
        self.count = max(0, count)
        self.listCount = max(0, listCount)
        self.rows = max(0, min(rows, self.listCount))
        self.card = card
        self.captions = captions
        self.folderButton = folderButton
    }

    /// Hauteur occupée par une carte, son nom éventuel et l'espace qui la sépare de la suivante.
    private static func pitch(card: CGSize, captions: Bool) -> CGFloat {
        card.height + (captions ? captionHeight : 0) + spacing
    }

    private var pitch: CGFloat { Self.pitch(card: card, captions: captions) }

    /// Largeur des cartes, des lignes et de l'en-tête. Avec une liste, les petites cartes s'élargissent.
    public var contentWidth: CGFloat { rows > 0 ? max(card.width, Self.listMinWidth) : card.width }

    public var size: CGSize {
        CGSize(width: contentWidth + Self.padding * 2, height: headerFrame.maxY + Self.padding)
    }

    public func cardFrame(_ index: Int) -> CGRect {
        CGRect(x: Self.padding, y: Self.padding + CGFloat(index) * pitch + (captions ? Self.captionHeight : 0),
               width: contentWidth, height: card.height)
    }

    public func captionFrame(_ index: Int) -> CGRect {
        CGRect(x: Self.padding, y: Self.padding + CGFloat(index) * pitch - 2,
               width: contentWidth, height: Self.captionHeight)
    }

    /// Zone visible de la liste (vide s'il n'y a pas de ligne).
    public var listFrame: CGRect {
        // Un panneau vide garde la place d'une carte, pour le message « aucun fichier ».
        let cards = CGFloat(max(count, 1)) * pitch - Self.spacing
        return CGRect(x: Self.padding, y: Self.padding + cards + (rows > 0 ? Self.listGap : 0),
                      width: contentWidth, height: CGFloat(rows) * Self.rowHeight)
    }

    /// Défilement maximal de la liste, en points. À 0, on voit les fichiers les plus récents.
    public var maxScroll: CGFloat { CGFloat(listCount - rows) * Self.rowHeight }

    /// Cadre de la ligne d'un fichier de la liste (`index` ≥ `count`), pour ce défilement.
    /// Il peut sortir de `listFrame` : la ligne est alors hors de vue.
    public func rowFrame(_ index: Int, scroll: CGFloat = 0) -> CGRect {
        let list = listFrame
        return CGRect(x: list.minX, y: list.minY + CGFloat(index - count) * Self.rowHeight - scroll,
                      width: list.width, height: Self.rowHeight)
    }

    /// Cadre d'un fichier, carte ou ligne.
    public func itemFrame(_ index: Int, scroll: CGFloat = 0) -> CGRect {
        index < count ? cardFrame(index) : rowFrame(index, scroll: scroll).intersection(listFrame)
    }

    public var headerFrame: CGRect {
        CGRect(x: Self.padding, y: listFrame.maxY + Self.headerGap, width: contentWidth, height: Self.headerHeight)
    }

    public var folderButtonFrame: CGRect {
        let header = headerFrame
        return CGRect(x: header.maxX - 28, y: header.minY - 2, width: 28, height: header.height + 4)
    }

    /// Bouton des réglages, à gauche du bouton dossier.
    public var settingsButtonFrame: CGRect {
        folderButtonFrame.offsetBy(dx: -30, dy: 0)
    }

    public func hit(at point: CGPoint, scroll: CGFloat = 0) -> StripHit? {
        if folderButton, folderButtonFrame.contains(point) { return .folderButton }
        if folderButton, settingsButtonFrame.contains(point) { return .settingsButton }
        for index in 0..<count where cardFrame(index).contains(point) { return .card(index) }
        let list = listFrame
        if list.contains(point) {
            let row = Int((point.y - list.minY + scroll) / Self.rowHeight)
            if row >= 0, row < listCount { return .row(count + row) }
        }
        return nil
    }

    /// Nombre de cartes affichables dans cette hauteur (du haut du Dock au haut de l'écran),
    /// sans dépasser `wanted`.
    public static func filesFitting(height: CGFloat, card: CGSize, captions: Bool, wanted: Int) -> Int {
        let usable = height - padding * 2 - headerHeight - headerGap + spacing
        let fitting = Int(usable / pitch(card: card, captions: captions))
        return max(1, min(wanted, fitting, maxFiles))
    }

    /// Répartit `total` fichiers dans cette hauteur : `wanted` cartes au plus, puis autant de lignes
    /// de liste visibles que la place restante le permet.
    public static func split(height: CGFloat, card: CGSize, captions: Bool, wanted: Int,
                             total: Int) -> (cards: Int, rows: Int) {
        let cards = min(filesFitting(height: height, card: card, captions: captions, wanted: wanted), max(0, total))
        let used = padding * 2 + headerHeight + headerGap
            + CGFloat(max(cards, 1)) * pitch(card: card, captions: captions) - spacing
        let rows = Int((height - used - listGap) / rowHeight)
        return (cards, max(0, min(rows, total - cards)))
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

/// Où afficher l'aperçu en grand : à côté du panneau, du côté le plus large.
public enum PreviewPlacement {
    public static let margin: CGFloat = 24
    public static let gap: CGFloat = 16
    /// Part de la place disponible que l'aperçu peut occuper : moyen, grand, maximum.
    public static let fractions: [CGFloat] = [0.5, 0.75, 1]

    /// `natural` : taille réelle de l'image en points. `alignY` : ordonnée (à l'écran) du centre de
    /// l'élément survolé ; l'aperçu se centre dessus, sans sortir de l'écran. Renvoie nil si la place manque.
    /// `upscale` : pour un document sans taille propre (PDF…), remplir la place au lieu de s'arrêter à `natural`.
    public static func frame(natural: CGSize, panel: CGRect, visible: CGRect, fraction: CGFloat = 1,
                             alignY: CGFloat? = nil, upscale: Bool = false) -> CGRect? {
        let inner = visible.insetBy(dx: margin, dy: margin)
        let left = CGRect(x: inner.minX, y: inner.minY, width: panel.minX - gap - inner.minX, height: inner.height)
        let right = CGRect(x: panel.maxX + gap, y: inner.minY, width: inner.maxX - panel.maxX - gap, height: inner.height)
        let onLeft = left.width >= right.width
        let area = onLeft ? left : right
        guard area.width >= 160, area.height >= 160 else { return nil }
        let limit = CGRect(x: 0, y: 0, width: area.width * fraction, height: area.height * fraction)
        let size = Geometry.fitted(natural, in: limit, upscale: upscale).size
        // Collé au panneau, à la hauteur de l'élément survolé.
        let x = onLeft ? area.maxX - size.width : area.minX
        let y = max(area.minY, min((alignY ?? area.midY) - size.height / 2, area.maxY - size.height))
        return CGRect(x: x, y: y, width: size.width, height: size.height).integral
    }
}
