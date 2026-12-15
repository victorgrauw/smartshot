import AppKit
import SmartShotCore

/// Ouvre et ferme le panneau, l'aperçu en grand, et la capture seule qui suit une nouvelle capture.
final class StripController {
    private enum Mode { case list, instant }

    private var panel: StripPanel?
    private var view: StripView?
    private var mode = Mode.list
    private var store: FolderStore?
    /// Réglages d'affichage du dossier montré (les siens, ou ceux par défaut).
    private var display = DisplaySettings()
    private var screen: NSScreen?
    private var monitor: Any?
    private var instantTimer: Timer?
    private var lastOutsideClose: (time: Date, point: NSPoint)?

    private var preview: NSPanel?
    private var previewImage: PreviewView?
    private var previewToken = 0

    /// Ouvre la fenêtre de réglages (bouton du panneau).
    var onOpenSettings: (() -> Void)?

    private var isListOpen: Bool { panel != nil && mode == .list }
    private var isDragging: Bool { view?.dragging == true }

    // MARK: Ancrage (un par icône du Dock)

    private func lastAnchor(_ name: String) -> NSPoint? {
        guard let values = UserDefaults.standard.array(forKey: "ancrage.\(name)") as? [Double], values.count == 2 else {
            return nil
        }
        return NSPoint(x: values[0], y: values[1])
    }

    private func saveAnchor(_ point: NSPoint, _ name: String) {
        UserDefaults.standard.set([Double(point.x), Double(point.y)], forKey: "ancrage.\(name)")
    }

    private var tileSize: CGFloat {
        let size = UserDefaults(suiteName: "com.apple.dock")?.double(forKey: "tilesize") ?? 0
        return size > 0 ? CGFloat(size) : 48
    }

    /// Répartition des fichiers : le nombre de cartes des réglages, le reste en liste, et la hauteur
    /// de la colonne qui défile sur cet écran.
    private func split(on screen: NSScreen, store: FolderStore) -> (cards: Int, viewHeight: CGFloat) {
        let captions = display.showNames || store.items.prefix(display.wantedFileCount).contains { !$0.isImage }
        // Du haut du Dock jusque sous la barre de menus, avec une petite marge.
        let bottom = screen.frame.minY + DockAnchor.band(tileSize: tileSize)
        return StripLayout.split(height: screen.visibleFrame.maxY - bottom - 12, card: display.card,
                                 captions: captions, wanted: display.wantedFileCount, total: store.items.count)
    }

    // MARK: Clic sur une icône du Dock

    func handleDockClick(document: FolderDoc, store: FolderStore) {
        let mouse = NSEvent.mouseLocation
        if panel != nil {
            let sameList = mode == .list && self.store === store
            close(reason: "clic sur l'icône", animated: !sameList ? false : true)
            if sameList { return }
        } else if let last = lastOutsideClose, Date().timeIntervalSince(last.time) < 1.0,
                  hypot(mouse.x - last.point.x, mouse.y - last.point.y) < 40 {
            // Le clic sur l'icône a déjà fermé le panneau (« clic ailleurs ») : c'était un second clic.
            lastOutsideClose = nil
            giveFocusBack()
            return
        }
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let screen = screen else { return }
        let last = lastAnchor(document.name).flatMap { screen.frame.contains($0) ? $0 : nil }
        let anchor = DockAnchor.resolve(mouse: mouse, screen: screen.frame, tileSize: tileSize, last: last)
        saveAnchor(anchor, document.name)
        openList(document: document, store: store, anchor: anchor, screen: screen)
    }

    private func openList(document: FolderDoc, store: FolderStore, anchor: NSPoint, screen: NSScreen) {
        display = .resolved(for: document.name)
        store.refresh()
        let split = split(on: screen, store: store)
        show(items: store.items, cards: split.cards, viewHeight: split.viewHeight, title: document.name, icon: document.icon,
             mode: .list, store: store, anchor: anchor, screen: screen)
    }

    // MARK: Nouvelle capture

    func showInstant(_ item: FanItem, document: FolderDoc, store: FolderStore) {
        guard UserDefaults.standard.bool(forKey: Prefs.instant), panel == nil else { return }
        let screens = NSScreen.screens
        guard let main = screens.first else { return }
        var anchor: NSPoint
        var screen = main
        if let last = lastAnchor(document.name), let home = screens.first(where: { $0.frame.contains(last) }) {
            anchor = last
            screen = home
        } else {
            // Icône jamais cliquée : en bas à droite, là où macOS montrait sa vignette.
            anchor = NSPoint(x: main.frame.maxX - 120, y: 0)
        }
        anchor.y = screen.frame.minY + DockAnchor.band(tileSize: tileSize)
        display = .resolved(for: document.name)
        show(items: [item], cards: 1, viewHeight: nil, title: document.name, icon: document.icon,
             mode: .instant, store: store, anchor: anchor, screen: screen)
        // La flèche à côté du titre ouvre toute la liste, au même endroit.
        view?.onExpand = { [weak self] in
            self?.close(reason: "ouvrir la liste", returnFocus: false, animated: false)
            self?.openList(document: document, store: store, anchor: anchor, screen: screen)
        }
        view?.onCopy = { [weak self] in
            Self.copy(item)
            self?.close(reason: "copie du fichier")
        }
        scheduleInstantClose(after: 6)
    }

    /// Met le fichier dans le presse-papiers : le fichier lui-même, et son image quand c'en est une,
    /// pour que « Coller » marche aussi bien dans le Finder que dans une app qui attend une image.
    private static func copy(_ item: FanItem) {
        let entry = NSPasteboardItem()
        entry.setString(item.url.absoluteString, forType: .fileURL)
        if item.isImage, let data = try? Data(contentsOf: item.url) {
            if item.url.pathExtension.lowercased() == "png" {
                entry.setData(data, forType: .png)
            } else if let tiff = NSImage(data: data)?.tiffRepresentation {
                entry.setData(tiff, forType: .tiff)
            }
        }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([entry])
        Log.info("Copié : \(item.url.lastPathComponent)")
    }

    private func scheduleInstantClose(after delay: TimeInterval) {
        instantTimer?.invalidate()
        instantTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self = self, self.mode == .instant, self.panel != nil else { return }
            // Tant que la souris est dessus ou qu'un glisser est en cours, la capture reste.
            if self.isDragging || self.view?.containsMouse == true {
                self.scheduleInstantClose(after: 1.5)
            } else {
                self.close(reason: "délai écoulé")
            }
        }
    }

    // MARK: Affichage

    private func show(items: [FanItem], cards: Int, viewHeight: CGFloat?, title: String, icon: NSImage?, mode: Mode, store: FolderStore,
                      anchor: NSPoint, screen: NSScreen) {
        self.mode = mode
        self.store = store
        self.screen = screen
        let strip = StripView()
        strip.title = title
        strip.icon = icon
        strip.showsNames = display.showNames
        strip.cardSize = display.card
        strip.contentWidth = CGFloat(display.panelWidth)
        strip.showsFolderButton = mode == .list
        strip.showsInstantButtons = mode == .instant
        strip.setItems(items, cards: cards, viewHeight: viewHeight)
        let frame = NSRect(origin: strip.layout.origin(anchor: anchor, screen: screen.frame), size: strip.layout.size)
        let panel = StripPanel.make(frame: frame, content: strip)
        panel.onCancel = { [weak self] in self?.close(reason: "Échap") }
        strip.onHover = { [weak self] index in self?.showPreview(index) }
        strip.onPress = { [weak self] in self?.hidePreview() }
        strip.onClick = { [weak self] index in self?.openFile(index) }
        strip.onOpenFolder = { [weak self] in
            NSWorkspace.shared.open(store.folder)
            self?.close(reason: "ouvrir dans le Finder", returnFocus: false)
        }
        strip.onOpenSettings = { [weak self] in
            self?.close(reason: "ouvrir les réglages", returnFocus: false)
            self?.onOpenSettings?()
        }
        strip.onDragBegan = { [weak self] in
            self?.hidePreview()
            // Invisible mais vivant : la vue reste la source du glisser, sans gêner le dépôt en dessous.
            self?.panel?.alphaValue = 0
            self?.panel?.ignoresMouseEvents = true
        }
        strip.onDragEnded = { [weak self] dropped in
            Log.info("Glisser terminé : \(dropped ? "déposé" : "annulé")")
            self?.close(reason: "fin du glisser", animated: false)
        }
        self.panel = panel
        self.view = strip

        // Ouverture : le panneau monte de quelques points en apparaissant.
        panel.alphaValue = 0
        panel.setFrame(frame.offsetBy(dx: 0, dy: -10), display: false)
        if mode == .list {
            NSApp.unhideWithoutActivation()
            panel.makeKeyAndOrderFront(nil)
            panel.makeFirstResponder(strip)
            monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                guard let self = self, !self.isDragging else { return }
                self.lastOutsideClose = (Date(), NSEvent.mouseLocation)
                self.close(reason: "clic ailleurs")
            }
        } else {
            // Capture seule : elle s'affiche sans prendre le clavier ni activer l'app.
            panel.orderFrontRegardless()
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
            panel.animator().setFrame(frame, display: true)
        }, completionHandler: { [weak strip] in strip?.refreshHover() })
        Log.info(mode == .list ? "Panneau ouvert : \(title) (\(items.count) fichiers)"
                               : "Nouveau fichier affiché : \(items.first?.url.lastPathComponent ?? "")")
    }

    /// La liste a changé pendant que le panneau est ouvert (nouveau fichier, suppression).
    func storeChanged(_ changed: FolderStore) {
        guard mode == .list, changed === store, let strip = view, let panel = panel, let screen = screen,
              !isDragging else { return }
        let split = split(on: screen, store: changed)
        hidePreview()
        let anchor = NSPoint(x: panel.frame.midX, y: panel.frame.minY)
        strip.setItems(changed.items, cards: split.cards, viewHeight: split.viewHeight)
        panel.setFrame(NSRect(origin: strip.layout.origin(anchor: anchor, screen: screen.frame), size: strip.layout.size),
                       display: true)
        strip.refreshHover()
    }

    /// Clic simple : une image s'ouvre dans Aperçu, un autre fichier dans son app habituelle
    /// (un sous-dossier, dans le Finder).
    private func openFile(_ index: Int) {
        guard let strip = view, index < strip.items.count else { return }
        let item = strip.items[index]
        if item.isImage {
            NSWorkspace.shared.open([item.url], withApplicationAt: URL(fileURLWithPath: "/System/Applications/Preview.app"),
                                    configuration: NSWorkspace.OpenConfiguration())
        } else {
            NSWorkspace.shared.open(item.url)
        }
        close(reason: "ouverture du fichier", returnFocus: false)
    }

    func close(reason: String, returnFocus: Bool = true, animated: Bool = true) {
        guard let panel = panel else { return }
        if let monitor = monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        instantTimer?.invalidate()
        instantTimer = nil
        hidePreview()
        let wasList = mode == .list
        self.panel = nil
        self.view = nil
        self.store = nil
        if animated && panel.alphaValue > 0 {
            panel.ignoresMouseEvents = true
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.1
                panel.animator().alphaValue = 0
            }, completionHandler: { panel.orderOut(nil) })
        } else {
            panel.orderOut(nil)
        }
        Log.info("Fermé (\(reason))")
        if wasList && returnFocus { giveFocusBack() }
    }

    /// Une autre app passe au premier plan : le panneau se ferme, sauf pendant un glisser.
    func otherAppActivated() {
        guard isListOpen, !isDragging else { return }
        close(reason: "autre app activée", returnFocus: false)
    }

    /// Rend la main à l'app où l'on était avant le clic sur l'icône.
    private func giveFocusBack() {
        guard NSApp.isActive, !NSApp.windows.contains(where: { $0.isVisible && $0.styleMask.contains(.titled) }) else {
            return
        }
        NSApp.hide(nil)
    }

    // MARK: Aperçu en grand

    private func showPreview(_ index: Int?) {
        guard let index = index, let strip = view, let panel = panel, let screen = screen,
              index < strip.items.count, !strip.dragging else {
            hidePreview()
            return
        }
        let item = strip.items[index]
        let scale = screen.backingScaleFactor
        // Une image s'affiche au plus à sa taille réelle ; un document (PDF…) n'en a pas et remplit la place ;
        // un fichier sans aperçu montre son icône.
        let isImage = item.isImage
        let isIcon = item.kind == .icon
        var natural = isIcon ? NSSize(width: 192, height: 192) : item.image.size
        if isImage, let real = Thumbnailer.pointSize(item.url) { natural = real }
        guard let frame = PreviewPlacement.frame(natural: natural, panel: panel.frame, visible: screen.visibleFrame,
                                                 fraction: display.previewFraction,
                                                 alignY: panel.frame.minY + strip.itemFrame(index).midY,
                                                 upscale: !isImage && !isIcon, chrome: PreviewView.chrome,
                                                 minWidth: PreviewView.minWidth) else {
            hidePreview()
            return
        }
        if preview == nil {
            let window = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = true
            window.level = .popUpMenu
            window.ignoresMouseEvents = true
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.appearance = NSAppearance(named: .vibrantDark)
            // Même fond translucide arrondi que le panneau.
            let background = NSVisualEffectView(frame: NSRect(origin: .zero, size: frame.size))
            background.material = .hudWindow
            background.blendingMode = .behindWindow
            background.state = .active
            background.maskImage = StripPanel.roundedMask(radius: StripLayout.cornerRadius)
            let content = PreviewView(frame: background.bounds)
            content.autoresizingMask = [.width, .height]
            background.addSubview(content)
            window.contentView = background
            preview = window
            previewImage = content
        }
        previewImage?.title = item.url.lastPathComponent
        previewImage?.isIcon = isIcon
        // La vignette agrandie tout de suite, l'image nette dès qu'elle est décodée.
        previewImage?.image = item.image
        preview?.setFrame(frame, display: true)
        preview?.orderFrontRegardless()
        preview?.invalidateShadow()

        previewToken += 1
        let token = previewToken
        let url = item.url
        guard !isIcon else { return }
        let maxPixel = max(frame.width, frame.height) * scale
        let size = frame.size
        DispatchQueue.global(qos: .userInteractive).async {
            let full = isImage ? Thumbnailer.cgImage(url, maxPixel: maxPixel)
                               : Thumbnailer.pdfPage(url, maxPixel: maxPixel)
                                 ?? Thumbnailer.quickLook(url, size: size, scale: scale, timeout: 5)
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.previewToken == token, let full = full else { return }
                self.previewImage?.image = NSImage(cgImage: full, size: NSSize(width: full.width, height: full.height))
            }
        }
    }

    private func hidePreview() {
        previewToken += 1
        preview?.orderOut(nil)
    }
}
