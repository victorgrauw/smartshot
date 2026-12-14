import AppKit
import SmartShotCore

/// Le contenu du panneau : en-tête, colonne de cartes, suivi de la souris et glisser-déposer.
/// Il se dessine par-dessus le fond translucide du panneau.
final class StripView: NSView, NSDraggingSource {
    var items: [FanItem] = [] { didSet { relayout() } }
    var title = "" { didSet { needsDisplay = true } }
    var icon: NSImage? { didSet { needsDisplay = true } }
    var showsNames = false { didSet { relayout() } }
    var cardSize = StripLayout.cardSizes[1] { didSet { relayout() } }
    /// Bouton « Ouvrir dans le Finder » (absent quand on montre une capture seule).
    var showsFolderButton = true { didSet { relayout() } }

    var onHover: ((Int?) -> Void)?
    var onPress: (() -> Void)?
    var onClick: ((Int) -> Void)?
    var onOpenFolder: (() -> Void)?
    var onOpenSettings: (() -> Void)?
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

    /// Indice du fichier survolé, nil ailleurs.
    var hoveredItem: Int? {
        if case .card(let index)? = hit { return index }
        return nil
    }

    private func relayout() {
        // Un fichier qui n'est pas une image ne se reconnaît qu'à son nom : on l'affiche toujours.
        let captions = showsNames || items.contains { !$0.isImage }
        layout = StripLayout(count: items.count, card: cardSize, captions: captions, folderButton: showsFolderButton)
        setFrameSize(layout.size)
        removeAllToolTips()
        if layout.folderButton {
            addToolTip(layout.folderButtonFrame, owner: "Ouvrir dans le Finder" as NSString, userData: nil)
            addToolTip(layout.settingsButtonFrame, owner: "Réglages de SmartShot" as NSString, userData: nil)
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
        hit = layout.hit(at: convert(window.mouseLocationOutsideOfEventStream, from: nil))
    }

    var containsMouse: Bool {
        guard let window = window else { return false }
        return bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
    }

    private func hit(_ event: NSEvent) -> StripHit? { layout.hit(at: convert(event.locationInWindow, from: nil)) }

    override func mouseMoved(with event: NSEvent) { hit = hit(event) }
    override func mouseEntered(with event: NSEvent) { hit = hit(event) }
    override func mouseExited(with event: NSEvent) { hit = nil }

    override func mouseDown(with event: NSEvent) {
        downPoint = convert(event.locationInWindow, from: nil)
        downHit = layout.hit(at: downPoint)
        onPress?()
    }

    override func mouseDragged(with event: NSEvent) {
        guard !dragging, case .card(let index)? = downHit, index < items.count else { return }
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
        case .card(let index): onClick?(index)
        case .folderButton: onOpenFolder?()
        case .settingsButton: onOpenSettings?()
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
        Geometry.fitted(items[index].image.size, in: layout.cardFrame(index).insetBy(dx: 8, dy: 8))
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

        if items.isEmpty {
            let empty = NSAttributedString(string: "Aucun fichier", attributes: [
                .font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.white.withAlphaComponent(0.55),
            ])
            let area = layout.cardFrame(0)
            let size = empty.size()
            empty.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: area.midY - size.height / 2))
            return
        }

        for index in items.indices {
            let card = layout.cardFrame(index)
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
                name.draw(in: layout.captionFrame(index).insetBy(dx: 4, dy: 2))
            }
        }
    }

    private func drawHeader() {
        let header = layout.headerFrame
        var x = header.minX + 2
        if let icon = icon {
            icon.draw(in: NSRect(x: x, y: header.midY - 11, width: 22, height: 22))
            x += 29
        }
        let right = layout.folderButton ? layout.settingsButtonFrame.minX - 4 : header.maxX
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        let titleText = NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor.white,
            .paragraphStyle: paragraph,
        ])
        let height = titleText.size().height
        titleText.draw(in: NSRect(x: x, y: header.midY - height / 2, width: max(0, right - x), height: height))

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
        let symbol = NSImage(systemSymbolName: name, accessibilityDescription: description)?
            .withSymbolConfiguration(.init(pointSize: 14, weight: .medium)
                .applying(.init(paletteColors: [.white.withAlphaComponent(hovered ? 1 : 0.7)])))
        if let symbol = symbol {
            symbol.draw(in: NSRect(x: button.midX - symbol.size.width / 2, y: button.midY - symbol.size.height / 2,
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
    private static func roundedMask(radius: CGFloat) -> NSImage {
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
