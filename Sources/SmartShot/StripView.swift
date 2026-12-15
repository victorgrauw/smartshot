import AppKit
import SmartShotCore

/// Le contenu du panneau : en-tête, liste des fichiers plus anciens, colonne de cartes des plus récents,
/// suivi de la souris, défilement de la liste et glisser-déposer.
/// Il se dessine par-dessus le fond translucide du panneau.
final class StripView: NSView, NSDraggingSource {
    private(set) var items: [FanItem] = []
    /// Nombre de fichiers montrés en carte ; les suivants sont dans la liste.
    private var cardCount = 0
    /// Hauteur offerte à la colonne qui défile (nil : tout montrer).
    private var viewHeight: CGFloat?
    /// Défilement de la colonne, en points : 0 montre les fichiers les plus récents.
    private(set) var scroll: CGFloat = 0
    var title = "" { didSet { needsDisplay = true } }
    var icon: NSImage? { didSet { needsDisplay = true } }
    var showsNames = false { didSet { relayout() } }
    var cardSize = StripLayout.cardSizes[1] { didSet { relayout() } }
    /// Largeur du contenu choisie dans les réglages.
    var contentWidth: CGFloat? { didSet { relayout() } }
    /// Bouton « Ouvrir dans le Finder » (absent quand on montre une capture seule).
    var showsFolderButton = true { didSet { relayout() } }
    /// Nouveau fichier affiché seul : titre cliquable (ouvre la liste) et bouton « Copier ».
    var showsInstantButtons = false { didSet { relayout() } }

    var onHover: ((Int?) -> Void)?
    var onPress: (() -> Void)?
    var onClick: ((Int) -> Void)?
    var onOpenFolder: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    var onExpand: (() -> Void)?
    var onCopy: (() -> Void)?
    var onDragBegan: (() -> Void)?
    var onDragEnded: ((Bool) -> Void)?

    private(set) var layout = StripLayout(count: 0, captions: false, folderButton: true)
    private(set) var dragging = false
    private var hit: StripHit? {
        didSet {
            guard hit != oldValue else { return }
            needsDisplay = true
            onHover?(hoveredItem)
        }
    }
    private var downHit: StripHit?
    private var downPoint = NSPoint.zero

    private static func item(_ hit: StripHit?) -> Int? {
        switch hit {
        case .card(let index)?, .row(let index)?: return index
        default: return nil
        }
    }

    /// Indice du fichier survolé (carte ou ligne), nil ailleurs.
    var hoveredItem: Int? { Self.item(hit) }

    /// Remplace les fichiers : les `cards` premiers en carte, les autres en liste, dans une colonne
    /// de `viewHeight` points de haut qui défile.
    func setItems(_ items: [FanItem], cards: Int, viewHeight: CGFloat? = nil) {
        self.items = items
        cardCount = min(max(cards, 0), items.count)
        self.viewHeight = viewHeight
        relayout()
    }

    /// Cadre d'un fichier dans la vue, carte ou ligne (réduit à sa partie visible).
    func itemFrame(_ index: Int) -> NSRect { layout.itemFrame(index, scroll: scroll) }

    private func relayout() {
        // Un fichier qui n'est pas une image ne se reconnaît qu'à son nom : on l'affiche toujours.
        let captions = showsNames || items.prefix(cardCount).contains { !$0.isImage }
        layout = StripLayout(count: cardCount, listCount: items.count - cardCount, viewHeight: viewHeight,
                             card: cardSize, width: contentWidth, captions: captions, folderButton: showsFolderButton,
                             instantButtons: showsInstantButtons)
        scroll = min(scroll, layout.maxScroll)
        setFrameSize(layout.size)
        removeAllToolTips()
        if layout.folderButton {
            addToolTip(layout.folderButtonFrame, owner: "Ouvrir dans le Finder" as NSString, userData: nil)
            addToolTip(layout.settingsButtonFrame, owner: "Réglages de SmartShot" as NSString, userData: nil)
        }
        if layout.instantButtons {
            addToolTip(layout.expandButtonFrame, owner: "Ouvrir toute la liste" as NSString, userData: nil)
            addToolTip(layout.copyButtonFrame, owner: "Copier" as NSString, userData: nil)
        }
        needsDisplay = true
    }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    /// La souris peut déjà être dans le panneau quand il apparaît : aucun événement n'arrive alors.
    func refreshHover() {
        guard let window = window else { return }
        hit = layout.hit(at: convert(window.mouseLocationOutsideOfEventStream, from: nil), scroll: scroll)
    }

    var containsMouse: Bool {
        guard let window = window else { return false }
        return bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
    }

    private func hit(_ event: NSEvent) -> StripHit? {
        layout.hit(at: convert(event.locationInWindow, from: nil), scroll: scroll)
    }

    /// La molette fait défiler toute la colonne, cartes comprises, où que soit la souris dans le panneau :
    /// en remontant vers les fichiers plus anciens, tout descend et les cartes sortent par le bas.
    override func scrollWheel(with event: NSEvent) {
        guard layout.maxScroll > 0 else { return }
        let delta = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY
                                                    : event.scrollingDeltaY * StripLayout.rowHeight
        let target = min(max(scroll + delta, 0), layout.maxScroll)
        guard target != scroll else { return }
        scroll = target
        needsDisplay = true
        hit = hit(event)
    }

    override func mouseMoved(with event: NSEvent) { hit = hit(event) }
    override func mouseEntered(with event: NSEvent) { hit = hit(event) }
    override func mouseExited(with event: NSEvent) { hit = nil }

    override func mouseDown(with event: NSEvent) {
        downPoint = convert(event.locationInWindow, from: nil)
        downHit = layout.hit(at: downPoint, scroll: scroll)
        onPress?()
    }

    override func mouseDragged(with event: NSEvent) {
        guard !dragging, let index = Self.item(downHit), index < items.count else { return }
        let point = convert(event.locationInWindow, from: nil)
        guard hypot(point.x - downPoint.x, point.y - downPoint.y) > 4 else { return }
        dragging = true
        let item = NSDraggingItem(pasteboardWriter: items[index].url as NSURL)
        item.setDraggingFrame(imageRect(index), contents: items[index].image)
        beginDraggingSession(with: [item], event: event, source: self)
    }

    override func mouseUp(with event: NSEvent) {
        defer { downHit = nil }
        guard !dragging, let down = downHit, hit(event) == down else { return }
        switch down {
        case .card(let index), .row(let index): onClick?(index)
        case .folderButton: onOpenFolder?()
        case .settingsButton: onOpenSettings?()
        case .expandButton: onExpand?()
        case .copyButton: onCopy?()
        }
    }

    func draggingSession(_ session: NSDraggingSession,
                         sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }

    func draggingSession(_ session: NSDraggingSession, willBeginAt screenPoint: NSPoint) { onDragBegan?() }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        dragging = false
        onDragEnded?(operation != [])
    }

    // MARK: Dessin

    private func imageRect(_ index: Int) -> NSRect {
        guard index < layout.count else { return rowIconRect(index) }
        return Geometry.fitted(items[index].image.size, in: layout.cardFrame(index, scroll: scroll).insetBy(dx: 8, dy: 8))
    }

    /// Petite vignette (ou icône) au début d'une ligne de la liste.
    private func rowIconRect(_ index: Int) -> NSRect {
        let row = layout.rowFrame(index, scroll: scroll)
        return Geometry.fitted(items[index].image.size, in: NSRect(x: row.minX + 6, y: row.midY - 9, width: 20, height: 18))
    }

    private func drawList() {
        guard layout.listCount > 0 else { return }
        let view = layout.viewFrame
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingMiddle
        for index in layout.count..<items.count {
            let row = layout.rowFrame(index, scroll: scroll)
            guard row.intersects(view) else { continue }
            let hovered = hit == .row(index)
            if hovered {
                NSColor.white.withAlphaComponent(0.2).setFill()
                NSBezierPath(roundedRect: row.insetBy(dx: 0, dy: 1), xRadius: 6, yRadius: 6).fill()
            }
            let icon = rowIconRect(index)
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(roundedRect: icon, xRadius: 2, yRadius: 2).addClip()
            items[index].image.draw(in: icon)
            NSGraphicsContext.restoreGraphicsState()
            let name = NSAttributedString(string: items[index].url.lastPathComponent, attributes: [
                .font: NSFont.systemFont(ofSize: 12),
                .foregroundColor: NSColor.white.withAlphaComponent(hovered ? 1 : 0.8),
                .paragraphStyle: paragraph,
            ])
            let height = name.size().height
            name.draw(in: NSRect(x: row.minX + 32, y: row.midY - height / 2, width: row.width - 38, height: height))
        }
        // Filet entre la liste et les cartes.
        NSColor.white.withAlphaComponent(0.12).setFill()
        NSRect(x: view.minX, y: layout.listBottom(scroll: scroll) - StripLayout.listGap / 2, width: view.width, height: 1).fill()
    }

    /// Repère de défilement, dans la marge de droite.
    private func drawScrollMark() {
        guard layout.maxScroll > 0 else { return }
        let view = layout.viewFrame
        let height = max(24, view.height * view.height / layout.contentHeight)
        let y = view.minY + (view.height - height) * scroll / layout.maxScroll
        NSColor.white.withAlphaComponent(0.3).setFill()
        NSBezierPath(roundedRect: NSRect(x: view.maxX + 5, y: y, width: 3, height: height),
                     xRadius: 1.5, yRadius: 1.5).fill()
    }

    override func draw(_ dirtyRect: NSRect) {
        // Voile sombre sur le fond translucide : le panneau reste lisible au-dessus d'une page claire.
        NSColor.black.withAlphaComponent(0.3).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: StripLayout.cornerRadius, yRadius: StripLayout.cornerRadius).fill()
        // Bordure du panneau.
        NSColor.white.withAlphaComponent(0.18).setStroke()
        let outline = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5),
                                   xRadius: StripLayout.cornerRadius, yRadius: StripLayout.cornerRadius)
        outline.lineWidth = 1
        outline.stroke()

        drawHeader()
        drawScrollMark()

        if items.isEmpty {
            let empty = NSAttributedString(string: "Aucun fichier", attributes: [
                .font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.white.withAlphaComponent(0.55),
            ])
            let area = layout.cardFrame(0)
            let size = empty.size()
            empty.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: area.midY - size.height / 2))
            return
        }

        // Tout ce qui défile est rogné à la zone sous l'en-tête.
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSBezierPath(rect: layout.viewFrame).addClip()
        drawList()

        for index in 0..<layout.count {
            let card = layout.cardFrame(index, scroll: scroll)
            guard card.insetBy(dx: 0, dy: -StripLayout.captionHeight).intersects(layout.viewFrame) else { continue }
            let hovered = hit == .card(index)
            let path = NSBezierPath(roundedRect: card, xRadius: 12, yRadius: 12)
            NSColor.white.withAlphaComponent(hovered ? 0.2 : 0.08).setFill()
            path.fill()

            let rect = imageRect(index)
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5).addClip()
            items[index].image.draw(in: rect)
            NSGraphicsContext.restoreGraphicsState()

            let border = NSBezierPath(roundedRect: card.insetBy(dx: 0.5, dy: 0.5), xRadius: 12, yRadius: 12)
            if hovered {
                NSColor.controlAccentColor.setStroke()
                border.lineWidth = 2
            } else {
                NSColor.white.withAlphaComponent(0.14).setStroke()
                border.lineWidth = 1
            }
            border.stroke()

            if layout.captions {
                let paragraph = NSMutableParagraphStyle()
                paragraph.alignment = .center
                paragraph.lineBreakMode = .byTruncatingMiddle
                let name = NSAttributedString(string: items[index].url.lastPathComponent, attributes: [
                    .font: NSFont.systemFont(ofSize: 11),
                    .foregroundColor: NSColor.white.withAlphaComponent(hovered ? 0.95 : 0.6),
                    .paragraphStyle: paragraph,
                ])
                name.draw(in: layout.captionFrame(index, scroll: scroll).insetBy(dx: 4, dy: 2))
            }
        }
    }

    private func drawHeader() {
        let header = layout.headerFrame
        if layout.instantButtons, hit == .expandButton {
            NSColor.white.withAlphaComponent(0.18).setFill()
            NSBezierPath(roundedRect: layout.expandButtonFrame, xRadius: 7, yRadius: 7).fill()
        }
        var x = header.minX + 2
        if let icon = icon {
            icon.draw(in: NSRect(x: x, y: header.midY - 11, width: 22, height: 22))
            x += 29
        }
        let right = layout.folderButton ? layout.settingsButtonFrame.minX - 4
            : layout.instantButtons ? layout.copyButtonFrame.minX - 26 : header.maxX
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        let titleText = NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor.white,
            .paragraphStyle: paragraph,
        ])
        let height = titleText.size().height
        titleText.draw(in: NSRect(x: x, y: header.midY - height / 2, width: max(0, right - x), height: height))

        if layout.instantButtons {
            // Flèche vers le haut juste après le titre : elle ouvre toute la liste.
            let arrowX = min(x + titleText.size().width, right) + 4
            drawSymbol("chevron.up", "Ouvrir toute la liste", size: 11, alpha: hit == .expandButton ? 1 : 0.7,
                       center: NSPoint(x: arrowX + 7, y: header.midY))
            drawButton("doc.on.doc", "Copier", in: layout.copyButtonFrame, hovered: hit == .copyButton)
        }

        guard layout.folderButton else { return }
        // Le panneau étant étroit, les boutons sont des icônes : réglages, puis dossier.
        drawButton("gearshape", "Réglages", in: layout.settingsButtonFrame, hovered: hit == .settingsButton)
        drawButton("folder", "Ouvrir dans le Finder", in: layout.folderButtonFrame, hovered: hit == .folderButton)
    }

    private func drawButton(_ name: String, _ description: String, in button: NSRect, hovered: Bool) {
        if hovered {
            NSColor.white.withAlphaComponent(0.18).setFill()
            NSBezierPath(roundedRect: button, xRadius: 7, yRadius: 7).fill()
        }
        drawSymbol(name, description, size: 14, alpha: hovered ? 1 : 0.7, center: NSPoint(x: button.midX, y: button.midY))
    }

    private func drawSymbol(_ name: String, _ description: String, size: CGFloat, alpha: CGFloat, center: NSPoint) {
        let symbol = NSImage(systemSymbolName: name, accessibilityDescription: description)?
            .withSymbolConfiguration(.init(pointSize: size, weight: .medium)
                .applying(.init(paletteColors: [.white.withAlphaComponent(alpha)])))
        if let symbol = symbol {
            symbol.draw(in: NSRect(x: center.x - symbol.size.width / 2, y: center.y - symbol.size.height / 2,
                                   width: symbol.size.width, height: symbol.size.height))
        }
    }
}

/// Panneau sans bordure système, au fond translucide arrondi, qui accepte le clavier (Échap).
final class StripPanel: NSPanel {
    var onCancel: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onCancel?() }

    static func make(frame: NSRect, content: StripView) -> StripPanel {
        let panel = StripPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                               backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.appearance = NSAppearance(named: .vibrantDark)

        let background = NSVisualEffectView(frame: NSRect(origin: .zero, size: frame.size))
        background.material = .hudWindow
        background.blendingMode = .behindWindow
        background.state = .active
        background.maskImage = roundedMask(radius: StripLayout.cornerRadius)
        background.autoresizingMask = [.width, .height]
        content.frame = background.bounds
        content.autoresizingMask = [.width, .height]
        background.addSubview(content)
        panel.contentView = background
        return panel
    }

    /// Masque étirable : coins arrondis, centre plein.
    static func roundedMask(radius: CGFloat) -> NSImage {
        let side = radius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}
