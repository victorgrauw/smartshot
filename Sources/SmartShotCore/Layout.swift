import CoreGraphics
import Foundation

/// Ce qui se trouve sous la souris dans le panneau. Cartes et lignes portent l'indice du fichier
/// (0 = le plus récent).
public enum StripHit: Equatable {
    case card(Int)
    case row(Int)
    case folderButton
    case settingsButton
    /// Nouveau fichier affiché seul : le titre et sa flèche, qui ouvrent toute la liste.
    case expandButton
    /// Nouveau fichier affiché seul : copier le fichier.
    case copyButton
    /// Nouveau fichier affiché seul : le mettre à la corbeille.
    case trashButton
    /// Épingle d'un fichier (carte ou ligne), visible au survol.
    case pin(Int)
}

/// Géométrie du panneau. Sous l'en-tête, une seule colonne qui défile d'un bloc : en bas les cartes
/// des fichiers les plus récents (la plus récente tout en bas, près du Dock), au-dessus la liste des
/// fichiers suivants, une ligne chacun, les plus anciens en haut. En défilant vers les plus anciens,
/// tout descend : les cartes sortent par le bas. Origine en bas à gauche.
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
    /// Largeurs de panneau réglables (largeur du contenu, sans les marges).
    public static let widths: ClosedRange<CGFloat> = 140...480
    public static let defaultWidth: CGFloat = 240
    /// Espace entre les cartes et la liste.
    public static let listGap: CGFloat = 10
    /// Plafond du nombre de cartes.
    public static let maxFiles = 15
    /// Nombre de cartes par défaut ; les fichiers suivants vont dans la liste.
    public static let defaultCards = 3
    /// Nombre de fichiers gardés en tout (cartes et liste).
    public static let maxListed = 60
    /// Tailles de carte proposées dans les réglages : petite, moyenne, grande.
    public static let cardSizes = [CGSize(width: 132, height: 88), CGSize(width: 176, height: 116),
                                   CGSize(width: 248, height: 162)]

    /// Nombre de cartes.
    public let count: Int
    /// Nombre de fichiers dans la liste, au-dessus des cartes.
    public let listCount: Int
    /// Hauteur de la zone qui défile (au plus celle du contenu).
    public let viewHeight: CGFloat
    public let card: CGSize
    /// Largeur choisie dans les réglages, nil pour celle des cartes.
    public let width: CGFloat?
    /// Une ligne de nom sous chaque carte.
    public let captions: Bool
    /// Boutons « Ouvrir dans le Finder » et « Réglages » dans l'en-tête.
    public let folderButton: Bool
    /// Nouveau fichier affiché seul : le titre ouvre la liste, et un bouton « Copier » est à droite.
    public let instantButtons: Bool
    /// Une épingle par fichier (dans la liste complète seulement).
    public var pins: Bool { folderButton }

    /// `viewHeight` : hauteur offerte à la colonne ; nil pour tout montrer sans défilement.
    public init(count: Int, listCount: Int = 0, viewHeight: CGFloat? = nil, card: CGSize = StripLayout.cardSizes[1],
                width: CGFloat? = nil, captions: Bool, folderButton: Bool, instantButtons: Bool = false) {
        self.instantButtons = instantButtons && !folderButton
        self.width = width.map { min(max($0, Self.widths.lowerBound), Self.widths.upperBound) }
        self.count = max(0, count)
        self.listCount = max(0, listCount)
        self.card = card
        self.captions = captions
        self.folderButton = folderButton
        let content = Self.contentHeight(cards: self.count, listCount: self.listCount, card: card, captions: captions)
        self.viewHeight = min(content, max(0, viewHeight ?? content))
    }

    /// Hauteur occupée par une carte, son nom éventuel et l'espace qui la sépare de la suivante.
    private static func pitch(card: CGSize, captions: Bool) -> CGFloat {
        card.height + (captions ? captionHeight : 0) + spacing
    }

    /// Hauteur du bloc des cartes. Un panneau vide garde la place d'une carte, pour « aucun fichier ».
    private static func cardsHeight(cards: Int, card: CGSize, captions: Bool) -> CGFloat {
        CGFloat(max(cards, 1)) * pitch(card: card, captions: captions) - spacing
    }

    private static func contentHeight(cards: Int, listCount: Int, card: CGSize, captions: Bool) -> CGFloat {
        cardsHeight(cards: cards, card: card, captions: captions)
            + (listCount > 0 ? listGap + CGFloat(listCount) * rowHeight : 0)
    }

    private var pitch: CGFloat { Self.pitch(card: card, captions: captions) }
    private var cardsHeight: CGFloat { Self.cardsHeight(cards: count, card: card, captions: captions) }

    /// Hauteur de tout ce qui défile.
    public var contentHeight: CGFloat {
        Self.contentHeight(cards: count, listCount: listCount, card: card, captions: captions)
    }

    /// Largeur des cartes, des lignes et de l'en-tête : celle des réglages, sinon celle des cartes
    /// (élargie quand il y a une liste).
    public var contentWidth: CGFloat {
        width ?? (listCount > 0 ? max(card.width, Self.listMinWidth) : card.width)
    }

    public var size: CGSize {
        CGSize(width: contentWidth + Self.padding * 2, height: headerFrame.maxY + Self.padding)
    }

    /// Zone visible de la colonne qui défile.
    public var viewFrame: CGRect {
        CGRect(x: Self.padding, y: Self.padding, width: contentWidth, height: viewHeight)
    }

    /// Défilement maximal, en points. À 0, on voit les fichiers les plus récents.
    public var maxScroll: CGFloat { max(0, contentHeight - viewHeight) }

    /// Cadre d'une carte pour ce défilement ; il peut sortir de `viewFrame`.
    public func cardFrame(_ index: Int, scroll: CGFloat = 0) -> CGRect {
        CGRect(x: Self.padding,
               y: Self.padding + CGFloat(index) * pitch + (captions ? Self.captionHeight : 0) - scroll,
               width: contentWidth, height: card.height)
    }

    public func captionFrame(_ index: Int, scroll: CGFloat = 0) -> CGRect {
        CGRect(x: Self.padding, y: Self.padding + CGFloat(index) * pitch - 2 - scroll,
               width: contentWidth, height: Self.captionHeight)
    }

    /// Bas de la liste (sa ligne la plus récente), pour ce défilement.
    public func listBottom(scroll: CGFloat = 0) -> CGFloat {
        Self.padding + cardsHeight + Self.listGap - scroll
    }

    /// Cadre de la ligne d'un fichier de la liste (`index` ≥ `count`) ; il peut sortir de `viewFrame`.
    public func rowFrame(_ index: Int, scroll: CGFloat = 0) -> CGRect {
        CGRect(x: Self.padding, y: listBottom(scroll: scroll) + CGFloat(index - count) * Self.rowHeight,
               width: contentWidth, height: Self.rowHeight)
    }

    /// Partie visible d'un fichier, carte ou ligne (vide s'il est hors de vue).
    public func itemFrame(_ index: Int, scroll: CGFloat = 0) -> CGRect {
        (index < count ? cardFrame(index, scroll: scroll) : rowFrame(index, scroll: scroll)).intersection(viewFrame)
    }

    public var headerFrame: CGRect {
        CGRect(x: Self.padding, y: viewFrame.maxY + Self.headerGap, width: contentWidth, height: Self.headerHeight)
    }

    public var folderButtonFrame: CGRect {
        let header = headerFrame
        return CGRect(x: header.maxX - 28, y: header.minY - 2, width: 28, height: header.height + 4)
    }

    /// Bouton « Copier » du nouveau fichier affiché seul, tout à droite de l'en-tête.
    public var copyButtonFrame: CGRect { folderButtonFrame }

    /// Bouton « Corbeille » du nouveau fichier affiché seul, à gauche de « Copier ».
    public var trashButtonFrame: CGRect { settingsButtonFrame }

    /// Zone du titre qui ouvre toute la liste : l'en-tête, jusqu'aux boutons de droite.
    public var expandButtonFrame: CGRect {
        let header = headerFrame
        return CGRect(x: header.minX - 4, y: header.minY - 2, width: trashButtonFrame.minX - header.minX,
                      height: header.height + 4)
    }

    /// Épingle d'un fichier : à droite de sa ligne, ou dans le coin haut droit de sa carte.
    public func pinFrame(_ index: Int, scroll: CGFloat = 0) -> CGRect {
        if index < count {
            let card = cardFrame(index, scroll: scroll)
            return CGRect(x: card.maxX - 28, y: card.maxY - 28, width: 24, height: 24)
        }
        let row = rowFrame(index, scroll: scroll)
        return CGRect(x: row.maxX - 24, y: row.minY, width: 24, height: row.height)
    }

    /// Défilement qui rend ce fichier entièrement visible, en bougeant le moins possible.
    public func scrollRevealing(_ index: Int, scroll: CGFloat) -> CGFloat {
        let frame = index < count ? cardFrame(index).insetBy(dx: 0, dy: captions ? -Self.captionHeight : 0)
                                  : rowFrame(index)
        let view = viewFrame
        var target = scroll
        if frame.maxY - target > view.maxY { target = frame.maxY - view.maxY }
        if frame.minY - target < view.minY { target = frame.minY - view.minY }
        return min(max(target, 0), maxScroll)
    }

    /// Bouton des réglages, à gauche du bouton dossier.
    public var settingsButtonFrame: CGRect {
        folderButtonFrame.offsetBy(dx: -30, dy: 0)
    }

    public func hit(at point: CGPoint, scroll: CGFloat = 0) -> StripHit? {
        if folderButton, folderButtonFrame.contains(point) { return .folderButton }
        if folderButton, settingsButtonFrame.contains(point) { return .settingsButton }
        if instantButtons, copyButtonFrame.contains(point) { return .copyButton }
        if instantButtons, trashButtonFrame.contains(point) { return .trashButton }
        if instantButtons, expandButtonFrame.contains(point) { return .expandButton }
        guard viewFrame.contains(point) else { return nil }
        for index in 0..<count where cardFrame(index, scroll: scroll).contains(point) {
            return pins && pinFrame(index, scroll: scroll).contains(point) ? .pin(index) : .card(index)
        }
        let above = point.y - listBottom(scroll: scroll)
        if above >= 0, Int(above / Self.rowHeight) < listCount {
            let index = count + Int(above / Self.rowHeight)
            return pins && pinFrame(index, scroll: scroll).contains(point) ? .pin(index) : .row(index)
        }
        return nil
    }

    /// Répartit `total` fichiers : `wanted` cartes au plus, le reste en liste, et la hauteur de la zone
    /// qui défile dans `height` (du haut du Dock au haut de l'écran). Quand la liste dépasse, la zone
    /// s'arrête sur une ligne entière.
    public static func split(height: CGFloat, card: CGSize, captions: Bool, wanted: Int,
                             total: Int) -> (cards: Int, viewHeight: CGFloat) {
        let cards = max(0, min(wanted, total, maxFiles))
        let available = max(0, height - padding * 2 - headerHeight - headerGap)
        let content = contentHeight(cards: cards, listCount: total - cards, card: card, captions: captions)
        guard content > available else { return (cards, content) }
        let fixed = cardsHeight(cards: cards, card: card, captions: captions) + listGap
        guard available > fixed else { return (cards, available) }
        return (cards, fixed + ((available - fixed) / rowHeight).rounded(.down) * rowHeight)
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
    /// `chrome` : place du cadre et du nom autour de l'image, comprise dans le résultat. `minWidth` : largeur
    /// minimale du résultat.
    public static func frame(natural: CGSize, panel: CGRect, visible: CGRect, fraction: CGFloat = 1,
                             alignY: CGFloat? = nil, upscale: Bool = false, chrome: CGSize = .zero,
                             minWidth: CGFloat = 0) -> CGRect? {
        let inner = visible.insetBy(dx: margin, dy: margin)
        let left = CGRect(x: inner.minX, y: inner.minY, width: panel.minX - gap - inner.minX, height: inner.height)
        let right = CGRect(x: panel.maxX + gap, y: inner.minY, width: inner.maxX - panel.maxX - gap, height: inner.height)
        let onLeft = left.width >= right.width
        let area = onLeft ? left : right
        guard area.width >= 160, area.height >= 160 else { return nil }
        let limit = CGRect(x: 0, y: 0, width: area.width * fraction - chrome.width,
                           height: area.height * fraction - chrome.height)
        guard limit.width > 0, limit.height > 0 else { return nil }
        let image = Geometry.fitted(natural, in: limit, upscale: upscale).size
        let size = CGSize(width: min(area.width, max(image.width + chrome.width, minWidth)),
                          height: image.height + chrome.height)
        // Collé au panneau, à la hauteur de l'élément survolé.
        let x = onLeft ? area.maxX - size.width : area.minX
        let y = max(area.minY, min((alignY ?? area.midY) - size.height / 2, area.maxY - size.height))
        return CGRect(x: x, y: y, width: size.width, height: size.height).integral
    }
}
