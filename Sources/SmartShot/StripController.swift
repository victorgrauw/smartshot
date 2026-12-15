import AppKit
import Quartz
import SmartShotCore

/// Ouvre et ferme le panneau, l'aperçu en grand, et le fichier seul qui suit une nouvelle capture.
final class StripController: NSObject, QLPreviewPanelDataSource {
    private enum Mode { case list, instant }

    private var panel: StripPanel?
    private var view: StripView?
    private var mode = Mode.list
    private var store: FolderStore?
    /// Réglages d'affichage du dossier montré (les siens, ou ceux par défaut).
    private var display = DisplaySettings()
    private var screen: NSScreen?
    /// Bas du panneau à l'écran (le haut du Dock, ou le bas de l'écran pour le raccourci clavier).
    private var bottom: CGFloat = 0
    private var monitor: Any?
    private var instantTimer: Timer?
    private var lastOutsideClose: (time: Date, point: NSPoint)?

    private var preview: NSPanel?
    private var previewImage: PreviewView?
    private var previewToken = 0
    private var quickLookURL: URL?
    private let pins = Pins.shared

    /// Ouvre la fenêtre de réglages (bouton du panneau).
    var onOpenSettings: (() -> Void)?
    /// Place prise au bord droit d'un écran par l'étagère des fichiers épinglés.
    var rightInset: ((NSScreen) -> CGFloat)?

    private var isListOpen: Bool { panel != nil && mode == .list }
    private var isDragging: Bool { view?.dragging == true }

    override init() {
        super.init()
        pins.onChange.append { [weak self] in self?.view?.pinned = Set(self?.pins.urls ?? []) }
    }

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
    /// de la colonne qui défile, du bas du panneau jusque sous la barre de menus.
    private func split(on screen: NSScreen, store: FolderStore) -> (cards: Int, viewHeight: CGFloat) {
        let captions = display.showNames || store.items.prefix(display.wantedFileCount).contains { !$0.isImage }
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

    // MARK: Raccourci clavier

    /// Le raccourci ouvre (ou referme) le panneau tout à droite de l'écran où se trouve la souris,
    /// à gauche de l'étagère des fichiers épinglés s'il y en a une.
    func toggleFromHotkey(document: FolderDoc, store: FolderStore) {
        if panel != nil {
            let sameList = mode == .list && self.store === store
            close(reason: "raccourci clavier", animated: sameList)
            if sameList { return }
        }
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main else {
            return
        }
        let settings = DisplaySettings.resolved(for: document.name)
        let width = CGFloat(settings.panelWidth) + StripLayout.padding * 2
        let right = screen.visibleFrame.maxX - 8 - (rightInset?(screen) ?? 0)
        openList(document: document, store: store,
                 anchor: NSPoint(x: right - width / 2, y: screen.visibleFrame.minY + 8), screen: screen)
    }

    private func openList(document: FolderDoc, store: FolderStore, anchor: NSPoint, screen: NSScreen) {
        display = .resolved(for: document.name)
        bottom = anchor.y
        store.refresh()
        let split = split(on: screen, store: store)
        show(items: store.items, cards: split.cards, viewHeight: split.viewHeight, title: document.name, icon: document.icon,
             mode: .list, store: store, anchor: anchor, screen: screen)
    }

    // MARK: Nouveau fichier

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
            // Icône absente du Dock (ou jamais cliquée) : en bas à droite, là où macOS montrait sa vignette.
            anchor = NSPoint(x: main.frame.maxX, y: 0)
        }
        anchor.y = screen.frame.minY + DockAnchor.band(tileSize: tileSize)
        let place = anchor
        display = .resolved(for: document.name)
        bottom = place.y
        show(items: [item], cards: 1, viewHeight: nil, title: document.name, icon: document.icon,
             mode: .instant, store: store, anchor: place, screen: screen)
        // La flèche à côté du titre ouvre toute la liste, au même endroit.
        view?.onExpand = { [weak self] in
            self?.close(reason: "ouvrir la liste", returnFocus: false, animated: false)
            self?.openList(document: document, store: store, anchor: place, screen: screen)
        }
        view?.onCopy = { [weak self] in
            Self.copy([item.url])
            self?.close(reason: "copie du fichier")
        }
        view?.onTrash = { [weak self] in
            Self.trash([item.url])
            self?.close(reason: "fichier mis à la corbeille")
        }
        scheduleInstantClose(after: 6)
    }

    // MARK: Actions sur les fichiers

    private static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "heic", "gif", "tiff", "tif", "bmp", "webp"]

    /// Met les fichiers dans le presse-papiers. Pour une image seule, son contenu y est aussi,
    /// pour que « Coller » marche dans le Finder comme dans une app qui attend une image.
    private static func copy(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        let entries: [NSPasteboardItem] = urls.map { url in
            let entry = NSPasteboardItem()
            entry.setString(url.absoluteString, forType: .fileURL)
            if urls.count == 1, imageExtensions.contains(url.pathExtension.lowercased()),
               let data = try? Data(contentsOf: url) {
                if url.pathExtension.lowercased() == "png" {
                    entry.setData(data, forType: .png)
                } else if let tiff = NSImage(data: data)?.tiffRepresentation {
                    entry.setData(tiff, forType: .tiff)
                }
            }
            return entry
        }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects(entries)
        Log.info("Copié : \(urls.map(\.lastPathComponent).joined(separator: ", "))")
    }

    /// À la corbeille (récupérable), jamais de suppression définitive.
    private static func trash(_ urls: [URL]) {
        for url in urls {
            do {
                try FileManager.default.trashItem(at: url, resultingItemURL: nil)
                Log.info("Mis à la corbeille : \(url.lastPathComponent)")
            } catch {
                Log.error("Corbeille impossible pour \(url.lastPathComponent) : \(error.localizedDescription)")
            }
        }
    }

    private func open(_ urls: [URL], with application: URL? = nil) {
        let preview = URL(fileURLWithPath: "/System/Applications/Preview.app")
        for url in urls {
            // Une image s'ouvre dans Aperçu, un autre fichier dans son app habituelle.
            let isImage = Self.imageExtensions.contains(url.pathExtension.lowercased())
            if let app = application ?? (isImage ? preview : nil) {
                NSWorkspace.shared.open([url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
            } else {
                NSWorkspace.shared.open(url)
            }
        }
        close(reason: "ouverture du fichier", returnFocus: false)
    }

    /// Coup d'œil du système sur un fichier (touche Espace).
    private func quickLook(_ url: URL) {
        close(reason: "Coup d'œil", returnFocus: false)
        quickLookURL = url
        NSApp.activate(ignoringOtherApps: true)
        guard let look = QLPreviewPanel.shared() else { return }
        look.dataSource = self
        look.makeKeyAndOrderFront(nil)
        look.reloadData()
        var observer: NSObjectProtocol?
        observer = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: look,
                                                          queue: .main) { [weak self] _ in
            if let observer = observer { NotificationCenter.default.removeObserver(observer) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self?.giveFocusBack() }
        }
    }

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { quickLookURL == nil ? 0 : 1 }
    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! { quickLookURL as NSURL? }

    private func rename(_ url: URL) {
        close(reason: "renommer", returnFocus: false)
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Renommer le fichier"
        alert.addButton(withTitle: "Renommer")
        alert.addButton(withTitle: "Annuler")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        field.stringValue = url.lastPathComponent
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        // Le nom est sélectionné sans son extension, comme dans le Finder.
        DispatchQueue.main.async {
            let stem = (url.lastPathComponent as NSString).deletingPathExtension
            field.currentEditor()?.selectedRange = NSRange(location: 0, length: (stem as NSString).length)
        }
        let confirmed = alert.runModal() == .alertFirstButtonReturn
        let name = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if confirmed, !name.isEmpty, name != url.lastPathComponent, !name.contains("/") {
            let target = url.deletingLastPathComponent().appendingPathComponent(name)
            do {
                try FileManager.default.moveItem(at: url, to: target)
                pins.replace(url, with: target)
                Log.info("Renommé : \(url.lastPathComponent) → \(name)")
            } catch {
                let failure = NSAlert()
                failure.messageText = "Impossible de renommer le fichier"
                failure.informativeText = error.localizedDescription
                failure.runModal()
            }
        }
        giveFocusBack()
    }

    // MARK: Menu du clic droit

    private func showMenu(for index: Int, event: NSEvent) {
        guard let strip = view, index < strip.items.count else { return }
        let urls = strip.targets(for: index)
        let single = urls.count == 1 ? urls[0] : nil
        let menu = NSMenu()
        func add(_ title: String, _ action: Selector, _ object: Any) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            item.representedObject = object
        }
        add(urls.count > 1 ? "Ouvrir les \(urls.count) fichiers" : "Ouvrir", #selector(menuOpen(_:)), urls)
        if let url = single {
            let apps = NSWorkspace.shared.urlsForApplications(toOpen: url).prefix(12)
            if !apps.isEmpty {
                let parent = menu.addItem(withTitle: "Ouvrir avec", action: nil, keyEquivalent: "")
                let submenu = NSMenu()
                for app in apps {
                    let item = submenu.addItem(withTitle: FileManager.default.displayName(atPath: app.path),
                                               action: #selector(menuOpenWith(_:)), keyEquivalent: "")
                    item.target = self
                    item.representedObject = [url, app]
                    let icon = NSWorkspace.shared.icon(forFile: app.path)
                    icon.size = NSSize(width: 16, height: 16)
                    item.image = icon
                }
                parent.submenu = submenu
            }
            add("Coup d'œil", #selector(menuQuickLook(_:)), url)
        }
        menu.addItem(.separator())
        add("Copier", #selector(menuCopy(_:)), urls)
        add("Afficher dans le Finder", #selector(menuReveal(_:)), urls)
        if let url = single {
            add(pins.contains(url) ? "Désépingler" : "Épingler à droite de l'écran", #selector(menuPin(_:)), url)
            add("Renommer…", #selector(menuRename(_:)), url)
        }
        menu.addItem(.separator())
        add(urls.count > 1 ? "Mettre les \(urls.count) fichiers à la corbeille" : "Mettre à la corbeille",
            #selector(menuTrash(_:)), urls)
        NSMenu.popUpContextMenu(menu, with: event, for: strip)
        strip.refreshHover()
    }

    @objc private func menuOpen(_ sender: NSMenuItem) { open(sender.representedObject as? [URL] ?? []) }
    @objc private func menuOpenWith(_ sender: NSMenuItem) {
        guard let pair = sender.representedObject as? [URL], pair.count == 2 else { return }
        open([pair[0]], with: pair[1])
    }
    @objc private func menuQuickLook(_ sender: NSMenuItem) {
        if let url = sender.representedObject as? URL { quickLook(url) }
    }
    @objc private func menuCopy(_ sender: NSMenuItem) {
        Self.copy(sender.representedObject as? [URL] ?? [])
        close(reason: "copie du fichier")
    }
    @objc private func menuReveal(_ sender: NSMenuItem) {
        NSWorkspace.shared.activateFileViewerSelecting(sender.representedObject as? [URL] ?? [])
        close(reason: "afficher dans le Finder", returnFocus: false)
    }
    @objc private func menuPin(_ sender: NSMenuItem) {
        if let url = sender.representedObject as? URL { pins.toggle(url) }
    }
    @objc private func menuRename(_ sender: NSMenuItem) {
        if let url = sender.representedObject as? URL { rename(url) }
    }
    /// Le panneau reste ouvert : la liste se met à jour toute seule.
    @objc private func menuTrash(_ sender: NSMenuItem) { Self.trash(sender.representedObject as? [URL] ?? []) }

    private func scheduleInstantClose(after delay: TimeInterval) {
        instantTimer?.invalidate()
        instantTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self = self, self.mode == .instant, self.panel != nil else { return }
            // Tant que la souris est dessus ou qu'un glisser est en cours, le fichier reste.
            if self.isDragging || self.view?.containsMouse == true {
                self.scheduleInstantClose(after: 1.5)
            } else {
                self.close(reason: "délai écoulé")
            }
        }
    }

    // MARK: Affichage

    private func show(items: [FanItem], cards: Int, viewHeight: CGFloat?, title: String, icon: NSImage?, mode: Mode,
                      store: FolderStore, anchor: NSPoint, screen: NSScreen) {
        self.mode = mode
        self.store = store
        self.screen = screen
        let strip = StripView()
        strip.title = title
        strip.icon = icon
        strip.showsNames = display.showNames
        strip.showsDates = display.showDates
        strip.cardSize = display.card
        strip.contentWidth = CGFloat(display.panelWidth)
        strip.showsFolderButton = mode == .list
        strip.showsInstantButtons = mode == .instant
        strip.pinned = Set(pins.urls)
        strip.setItems(items, cards: cards, viewHeight: viewHeight)
        let frame = NSRect(origin: strip.layout.origin(anchor: anchor, screen: screen.frame), size: strip.layout.size)
        let panel = StripPanel.make(frame: frame, content: strip)
        panel.onCancel = { [weak self, weak strip] in
            // Échap efface d'abord la recherche, puis ferme.
            if strip?.clearSearch() != true { self?.close(reason: "Échap") }
        }
        strip.onHover = { [weak self] index in self?.showPreview(index) }
        strip.onPress = { [weak self] in self?.hidePreview() }
        strip.onClick = { [weak self, weak strip] index in
            guard let strip = strip, index < strip.items.count else { return }
            self?.open([strip.items[index].url])
        }
        strip.onOpenFolder = { [weak self] in
            NSWorkspace.shared.open(store.folder)
            self?.close(reason: "ouvrir dans le Finder", returnFocus: false)
        }
        strip.onOpenSettings = { [weak self] in
            self?.close(reason: "ouvrir les réglages", returnFocus: false)
            self?.onOpenSettings?()
        }
        strip.onSearch = { store.search($0) }
        strip.onNeedMore = { store.loadMore() }
        strip.onTogglePin = { [weak self, weak strip] index in
            guard let strip = strip, index < strip.items.count else { return }
            self?.pins.toggle(strip.items[index].url)
        }
        strip.onCopyItems = { [weak self] urls in
            Self.copy(urls)
            self?.close(reason: "copie du fichier")
        }
        strip.onQuickLook = { [weak self, weak strip] index in
            guard let strip = strip, index < strip.items.count else { return }
            self?.quickLook(strip.items[index].url)
        }
        strip.onContextMenu = { [weak self] index, event in self?.showMenu(for: index, event: event) }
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
            // Fichier seul : il s'affiche sans prendre le clavier ni activer l'app.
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

    /// La liste a changé pendant que le panneau est ouvert (nouveau fichier, suppression, recherche).
    func storeChanged(_ changed: FolderStore) {
        guard mode == .list, changed === store, let strip = view, let panel = panel, let screen = screen,
              !isDragging else { return }
        let split = split(on: screen, store: changed)
        hidePreview()
        // Le panneau garde son bord droit et son bas : il ne saute pas quand la liste change de taille.
        let old = panel.frame
        strip.setItems(changed.items, cards: split.cards, viewHeight: split.viewHeight)
        let size = strip.layout.size
        panel.setFrame(NSRect(x: old.maxX - size.width, y: old.minY, width: size.width, height: size.height), display: true)
        strip.refreshHover()
    }

    func close(reason: String, returnFocus: Bool = true, animated: Bool = true) {
        guard let panel = panel else { return }
        if let monitor = monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        instantTimer?.invalidate()
        instantTimer = nil
        hidePreview()
        let wasList = mode == .list
        // La prochaine ouverture repart des derniers fichiers, sans recherche.
        if wasList { store?.resetView() }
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
