import AppKit
import SmartShotCore

/// Les fichiers épinglés : ils restent affichés au bord droit de l'écran jusqu'à ce qu'on les désépingle.
final class Pins {
    static let shared = Pins()
    private static let key = "epingles"

    private(set) var urls: [URL]
    /// Appelé à chaque changement (plusieurs écouteurs : l'étagère, le panneau).
    var onChange: [() -> Void] = []

    private init() {
        let paths = UserDefaults.standard.stringArray(forKey: Self.key) ?? []
        urls = paths.map { URL(fileURLWithPath: $0) }.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    func contains(_ url: URL) -> Bool { urls.contains { $0.path == url.path } }

    func toggle(_ url: URL) {
        if contains(url) { urls.removeAll { $0.path == url.path } } else { urls.append(url) }
        save()
    }

    /// Un fichier renommé garde son épingle.
    func replace(_ old: URL, with new: URL) {
        guard let index = urls.firstIndex(where: { $0.path == old.path }) else { return }
        urls[index] = new
        save()
    }

    /// Retire les épingles des fichiers qui n'existent plus (supprimés, déplacés).
    func prune() {
        let kept = urls.filter { FileManager.default.fileExists(atPath: $0.path) }
        guard kept.count != urls.count else { return }
        urls = kept
        save()
    }

    private func save() {
        UserDefaults.standard.set(urls.map(\.path), forKey: Self.key)
        onChange.forEach { $0() }
    }
}

/// Colonne des fichiers épinglés, au bord droit de l'écran par défaut. Chaque vignette se glisse autant
/// de fois qu'on veut, s'ouvre d'un clic, et se retire par son bouton. La colonne se déplace en la
/// saisissant par sa poignée du haut (ou par son bord).
final class ShelfView: NSView, NSDraggingSource {
    static let tile = CGSize(width: 84, height: 62)
    static let padding: CGFloat = 10
    static let spacing: CGFloat = 8
    static let width = tile.width + padding * 2
    /// Bande du haut qui sert de poignée pour déplacer la colonne.
    static let grip: CGFloat = 14

    var items: [(url: URL, image: NSImage)] = [] { didSet { needsDisplay = true; resetToolTips() } }
    var onOpen: ((URL) -> Void)?
    var onUnpin: ((URL) -> Void)?

    private var hovered: Int? { didSet { if hovered != oldValue { needsDisplay = true } } }
    private var overButton = false { didSet { if overButton != oldValue { needsDisplay = true } } }
    private var down: (index: Int, button: Bool, point: NSPoint)?
    private var dragging = false

    static func height(count: Int) -> CGFloat {
        grip + padding * 2 + CGFloat(count) * tile.height + CGFloat(max(0, count - 1)) * spacing
    }

    /// Le premier épinglé en haut.
    private func tileFrame(_ index: Int) -> NSRect {
        NSRect(x: Self.padding, y: bounds.height - Self.grip - Self.padding - Self.tile.height
                 - CGFloat(index) * (Self.tile.height + Self.spacing),
               width: Self.tile.width, height: Self.tile.height)
    }

    private func buttonFrame(_ index: Int) -> NSRect {
        let tile = tileFrame(index)
        return NSRect(x: tile.maxX - 24, y: tile.maxY - 24, width: 22, height: 22)
    }

    private func resetToolTips() {
        removeAllToolTips()
        for index in items.indices {
            addToolTip(tileFrame(index), owner: items[index].url.lastPathComponent as NSString, userData: nil)
        }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    private func locate(_ event: NSEvent) -> (index: Int, button: Bool)? {
        let point = convert(event.locationInWindow, from: nil)
        guard let index = items.indices.first(where: { tileFrame($0).contains(point) }) else { return nil }
        return (index, buttonFrame(index).contains(point))
    }

    private func track(_ event: NSEvent) {
        let place = locate(event)
        hovered = place?.index
        overButton = place?.button ?? false
    }

    override func mouseMoved(with event: NSEvent) { track(event) }
    override func mouseEntered(with event: NSEvent) { track(event) }
    override func mouseExited(with event: NSEvent) { hovered = nil; overButton = false }

    override func mouseDown(with event: NSEvent) {
        down = locate(event).map { ($0.index, $0.button, convert(event.locationInWindow, from: nil)) }
        // Hors d'une vignette (poignée, bord) : on déplace la colonne.
        if down == nil { window?.performDrag(with: event) }
    }

    override func mouseDragged(with event: NSEvent) {
        guard !dragging, let down = down, !down.button, down.index < items.count else { return }
        let point = convert(event.locationInWindow, from: nil)
        guard hypot(point.x - down.point.x, point.y - down.point.y) > 4 else { return }
        dragging = true
        let item = NSDraggingItem(pasteboardWriter: items[down.index].url as NSURL)
        item.setDraggingFrame(imageRect(down.index), contents: items[down.index].image)
        beginDraggingSession(with: [item], event: event, source: self)
    }

    override func mouseUp(with event: NSEvent) {
        defer { down = nil }
        guard !dragging, let down = down, let up = locate(event), up.index == down.index, up.button == down.button,
              down.index < items.count else { return }
        if down.button { onUnpin?(items[down.index].url) } else { onOpen?(items[down.index].url) }
    }

    func draggingSession(_ session: NSDraggingSession,
                         sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        dragging = false
    }

    private func imageRect(_ index: Int) -> NSRect {
        Geometry.fitted(items[index].image.size, in: tileFrame(index).insetBy(dx: 6, dy: 6))
    }

    override func draw(_ dirtyRect: NSRect) {
        let radius: CGFloat = 16
        NSColor.black.withAlphaComponent(0.3).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        NSColor.white.withAlphaComponent(0.18).setStroke()
        let outline = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: radius, yRadius: radius)
        outline.lineWidth = 1
        outline.stroke()
        // Poignée.
        NSColor.white.withAlphaComponent(0.35).setFill()
        NSBezierPath(roundedRect: NSRect(x: bounds.midX - 14, y: bounds.height - Self.grip - 1, width: 28, height: 4),
                     xRadius: 2, yRadius: 2).fill()

        for index in items.indices {
            let tile = tileFrame(index)
            let active = hovered == index
            NSColor.white.withAlphaComponent(active ? 0.2 : 0.08).setFill()
            NSBezierPath(roundedRect: tile, xRadius: 9, yRadius: 9).fill()
            let rect = imageRect(index)
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4).addClip()
            items[index].image.draw(in: rect)
            NSGraphicsContext.restoreGraphicsState()
            let border = NSBezierPath(roundedRect: tile.insetBy(dx: 0.5, dy: 0.5), xRadius: 9, yRadius: 9)
            (active ? NSColor.controlAccentColor : NSColor.white.withAlphaComponent(0.14)).setStroke()
            border.lineWidth = active ? 2 : 1
            border.stroke()

            guard active else { continue }
            // Bouton pour désépingler, visible au survol.
            let button = buttonFrame(index)
            NSColor.black.withAlphaComponent(overButton ? 0.75 : 0.5).setFill()
            NSBezierPath(roundedRect: button, xRadius: 6, yRadius: 6).fill()
            let symbol = NSImage(systemSymbolName: "pin.slash.fill", accessibilityDescription: "Désépingler")?
                .withSymbolConfiguration(.init(pointSize: 10, weight: .medium)
                    .applying(.init(paletteColors: [.white.withAlphaComponent(overButton ? 1 : 0.8)])))
            if let symbol = symbol {
                symbol.draw(in: NSRect(x: button.midX - symbol.size.width / 2, y: button.midY - symbol.size.height / 2,
                                       width: symbol.size.width, height: symbol.size.height))
            }
        }
    }
}

final class ShelfController {
    private var panel: StripPanel?
    private var view: ShelfView?
    private var images: [String: NSImage] = [:]
    private let pins = Pins.shared

    /// Position choisie, en décalage depuis le coin haut droit de l'écran : elle vaut pour tout écran.
    private static let positionKey = "etagere.decalage"
    /// Vrai pendant qu'on replace la colonne nous-mêmes, pour ne pas prendre cela pour un déplacement.
    private var placing = false

    /// Largeur prise au bord droit de cet écran par l'étagère (0 si elle n'y est pas, ou si on l'a déplacée ailleurs).
    func inset(on screen: NSScreen) -> CGFloat {
        guard let panel = panel, panel.isVisible, panel.screen == screen,
              panel.frame.maxX > screen.visibleFrame.maxX - 40 else { return 0 }
        return screen.visibleFrame.maxX - panel.frame.minX
    }

    /// Coin haut gauche choisi en déplaçant la colonne, reporté sur cet écran et gardé dedans.
    private func savedCorner(on visible: NSRect) -> NSPoint? {
        guard let values = UserDefaults.standard.array(forKey: Self.positionKey) as? [Double], values.count == 2 else {
            return nil
        }
        let x = min(max(visible.maxX - values[0], visible.minX), visible.maxX - ShelfView.width)
        let y = min(max(visible.maxY - values[1], visible.minY + 60), visible.maxY)
        return NSPoint(x: x, y: y)
    }

    func start() {
        pins.onChange.append { [weak self] in self?.refresh() }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.refresh() }
        refresh()
    }

    private func thumbnail(_ url: URL) -> NSImage {
        if let image = images[url.path] { return image }
        // L'icône tout de suite, la vraie vignette dès qu'elle est prête.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let cg = Thumbnailer.pdfPage(url, maxPixel: 240) ?? Thumbnailer.cgImage(url, maxPixel: 240)
                ?? Thumbnailer.quickLook(url, size: CGSize(width: 120, height: 120))
            guard let cg = cg else { return }
            DispatchQueue.main.async {
                self?.images[url.path] = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
                self?.refresh()
            }
        }
        return NSWorkspace.shared.icon(forFile: url.path)
    }

    func refresh() {
        pins.prune()
        guard let screen = TargetScreen.current, !pins.urls.isEmpty else {
            panel?.orderOut(nil)
            return
        }
        let visible = screen.visibleFrame
        // Ce qui dépasse la hauteur de l'écran n'est pas montré.
        let room = Int((visible.height - 40 - ShelfView.padding * 2 + ShelfView.spacing)
                       / (ShelfView.tile.height + ShelfView.spacing))
        let shown = Array(pins.urls.prefix(max(1, room)))
        let size = NSSize(width: ShelfView.width, height: ShelfView.height(count: shown.count))
        // Là où on l'a posée (repérée par son coin haut gauche : elle grandit vers le bas), sinon au bord droit.
        var frame = NSRect(x: visible.maxX - size.width - 8, y: visible.midY - size.height / 2,
                           width: size.width, height: size.height)
        if let corner = savedCorner(on: visible) {
            frame.origin = NSPoint(x: corner.x, y: corner.y - size.height)
        }
        if panel == nil {
            let content = ShelfView()
            content.onOpen = { NSWorkspace.shared.open($0) }
            content.onUnpin = { [weak self] in self?.pins.toggle($0) }
            let made = StripPanel.make(frame: frame, content: content, radius: 16)
            // Elle ne prend jamais le clavier et reste sous le panneau et les menus.
            made.allowsKey = false
            made.level = .floating
            panel = made
            view = content
            NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification, object: made,
                                                   queue: .main) { [weak self, weak made] _ in
                guard let self = self, let made = made, !self.placing,
                      let visible = (made.screen ?? TargetScreen.current)?.visibleFrame else { return }
                UserDefaults.standard.set([Double(visible.maxX - made.frame.minX), Double(visible.maxY - made.frame.maxY)],
                                          forKey: Self.positionKey)
            }
        }
        placing = true
        panel?.setFrame(frame, display: true)
        placing = false
        view?.items = shown.map { ($0, thumbnail($0)) }
        panel?.orderFrontRegardless()
    }
}
