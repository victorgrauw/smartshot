import AppKit
import SmartShotCore
import SwiftUI
import UniformTypeIdentifiers

final class SettingsModel: ObservableObject {
    private let library: Library
    @Published var documents: [FolderDoc] = []
    @Published var capturesHere = false
    @Published var canRestore = false
    @Published var elsewhere = false
    @Published var instant = false
    @Published var loginItem = false
    @Published var message: String?
    /// Réglages d'affichage par défaut.
    @Published var defaults = DisplaySettings()
    /// Réglages propres à certains dossiers, par nom de document.
    @Published var custom: [String: DisplaySettings] = [:]
    /// Change à chaque modification d'icône, pour forcer le rafraîchissement des lignes.
    @Published var iconVersion = 0
    /// Raccourci clavier global (« ⌃⌥⌘S »), nil s'il n'y en a pas.
    @Published var shortcut: String?
    /// Vrai pendant qu'on attend la frappe du nouveau raccourci.
    @Published var recording = false
    @Published var autoUpdate = true
    @Published var activeScreen = true
    @Published var updateStatus = ""
    @Published var updateAvailable: String?
    private var recorder: Any?

    init(library: Library) {
        self.library = library
        refresh()
    }

    /// Dossier où SmartShot propose d'envoyer les captures de macOS.
    var captureFolder: URL { library.defaultFolder }

    func refresh() {
        documents = library.documents
        capturesHere = ScreenCapturePrefs.pointsTo(captureFolder)
        canRestore = ScreenCapturePrefs.canRestoreLocation
        elsewhere = ScreenCapturePrefs.goesElsewhere
        instant = UserDefaults.standard.bool(forKey: Prefs.instant)
        loginItem = LoginItem.isEnabled
        defaults = DisplaySettings.defaults
        shortcut = Hotkey.combo?.label
        autoUpdate = Updater.automatic
        activeScreen = TargetScreen.followsActive
        updateStatus = Updater.shared.status
        updateAvailable = Updater.shared.available
        Updater.shared.onChange = { [weak self] in
            self?.updateStatus = Updater.shared.status
            self?.updateAvailable = Updater.shared.available
        }
        var custom: [String: DisplaySettings] = [:]
        for document in documents {
            custom[document.name] = DisplaySettings.custom(for: document.name)
        }
        self.custom = custom
    }

    // MARK: Raccourci clavier

    /// Attend la prochaine frappe : avec ⌘, ⌃ ou ⌥ elle devient le raccourci ; Échap annule.
    func recordShortcut() {
        stopRecording()
        recording = true
        recorder = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }
            if event.keyCode == 53 {
                self.stopRecording()
            } else if let combo = Hotkey.combo(from: event) {
                Hotkey.combo = combo
                self.shortcut = combo.label
                self.stopRecording()
            }
            return nil
        }
    }

    func stopRecording() {
        if let recorder = recorder { NSEvent.removeMonitor(recorder) }
        recorder = nil
        recording = false
    }

    func clearShortcut() {
        stopRecording()
        Hotkey.combo = nil
        shortcut = nil
    }

    // MARK: Mise à jour

    var version: String { Updater.shared.current }

    /// Écran du nouveau fichier et des épingles : celui où l'on travaille, ou toujours le principal.
    var onScreenChoice: (() -> Void)?

    func setActiveScreen(_ on: Bool) {
        TargetScreen.followsActive = on
        activeScreen = on
        onScreenChoice?()
    }

    func setAutoUpdate(_ on: Bool) {
        Updater.automatic = on
        autoUpdate = on
    }

    func checkForUpdate() {
        updateStatus = "Vérification…"
        Updater.shared.check(installing: false)
    }

    func installUpdate() { Updater.shared.install() }

    // MARK: Affichage

    func setDefaults(_ settings: DisplaySettings) {
        DisplaySettings.defaults = settings
        defaults = settings
    }

    /// nil : le dossier suit de nouveau les réglages par défaut.
    func setCustom(_ settings: DisplaySettings?, for document: FolderDoc) {
        DisplaySettings.setCustom(settings, for: document.name)
        custom[document.name] = settings
    }

    // MARK: Dossiers

    func addFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Ajouter"
        panel.message = "Choisissez le dossier à afficher depuis le Dock."
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        if library.add(folder: folder) != nil {
            message = nil
            refresh()
        } else {
            message = "Impossible de créer l'icône de ce dossier."
        }
    }

    func reveal(_ document: FolderDoc) {
        NSWorkspace.shared.activateFileViewerSelecting([document.url])
    }

    func chooseIcon(for document: FolderDoc) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image, .icns]
        panel.prompt = "Choisir"
        panel.message = "Choisissez une image carrée (PNG ou ICNS) pour l'icône de « \(document.name) »."
        guard panel.runModal() == .OK, let url = panel.url, let image = NSImage(contentsOf: url) else { return }
        setIcon(image, for: document)
    }

    func applyIcon(_ image: NSImage, for document: FolderDoc) {
        setIcon(image, for: document)
    }

    func resetIcon(for document: FolderDoc) {
        setIcon(nil, for: document)
    }

    private func setIcon(_ image: NSImage?, for document: FolderDoc) {
        if NSWorkspace.shared.setIcon(image, forFile: document.url.path, options: []) {
            message = "Icône changée. Si le Dock garde l'ancienne, retirez l'icône du Dock puis ajoutez-la de nouveau."
        } else {
            message = "Impossible de changer l'icône."
        }
        iconVersion += 1
    }

    func remove(_ document: FolderDoc) {
        library.remove(document)
        DisplaySettings.setCustom(nil, for: document.name)
        message = "« \(document.name) » est dans la corbeille. Retirez aussi son icône du Dock en la glissant hors du Dock."
        refresh()
    }

    // MARK: Captures de macOS

    func sendCapturesHere() {
        try? FileManager.default.createDirectory(at: captureFolder, withIntermediateDirectories: true)
        ScreenCapturePrefs.sendCaptures(to: captureFolder)
        refresh()
    }

    func restoreLocation() {
        ScreenCapturePrefs.restoreLocation()
        refresh()
    }

    /// Capture seule au-dessus de l'icône : elle remplace la vignette flottante de macOS,
    /// qui retarde l'arrivée du fichier d'environ cinq secondes.
    func setInstant(_ on: Bool) {
        let defaults = UserDefaults.standard
        if on {
            if defaults.object(forKey: Prefs.oldThumbnail) == nil {
                defaults.set(ScreenCapturePrefs.floatingThumbnail, forKey: Prefs.oldThumbnail)
            }
            ScreenCapturePrefs.setFloatingThumbnail(false)
        } else {
            ScreenCapturePrefs.setFloatingThumbnail((defaults.object(forKey: Prefs.oldThumbnail) as? Bool) ?? true)
            defaults.removeObject(forKey: Prefs.oldThumbnail)
        }
        defaults.set(on, forKey: Prefs.instant)
        refresh()
    }

    func setLoginItem(_ on: Bool) {
        message = LoginItem.setEnabled(on)
        refresh()
    }
}

/// Les quatre réglages d'affichage, pour les réglages par défaut comme pour un dossier.
struct DisplayControls: View {
    @Binding var settings: DisplaySettings

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Afficher le nom des fichiers sous les photos mises en avant", isOn: $settings.showNames)
            Toggle("Dans la liste, afficher la date (« Hier 21:26 ») à la place du nom", isOn: $settings.showDates)
            Stepper(value: $settings.fileCount, in: 1...StripLayout.maxFiles) {
                Text("Photos mises en avant en bas : \(settings.fileCount)")
            }
            Text("Les plus récentes, en grande vignette. Les suivantes sont dans la liste au-dessus.")
                .font(.caption).foregroundStyle(.secondary)
            Picker("Hauteur des photos mises en avant", selection: $settings.cardSize) {
                Text("Petite").tag(0)
                Text("Moyenne").tag(1)
                Text("Grande").tag(2)
            }
            .pickerStyle(.segmented)
            HStack {
                Text("Largeur du panneau")
                Slider(value: $settings.panelWidth, in: Double(StripLayout.widths.lowerBound)...Double(StripLayout.widths.upperBound), step: 20)
                Text("\(Int(settings.panelWidth)) pt").monospacedDigit().frame(width: 52, alignment: .trailing)
            }
            Picker("Taille de l'aperçu au survol", selection: $settings.previewSize) {
                Text("Moyen").tag(0)
                Text("Grand").tag(1)
                Text("Maximum").tag(2)
            }
            .pickerStyle(.segmented)
        }
    }
}

/// L'icône d'un dossier, que l'on peut glisser telle quelle dans le Dock.
struct DraggableIcon: View {
    let document: FolderDoc
    let size: CGFloat

    var body: some View {
        Image(nsImage: document.icon).resizable().frame(width: size, height: size)
            .onDrag { NSItemProvider(object: document.url as NSURL) } preview: {
                Image(nsImage: document.icon).resizable().frame(width: 64, height: 64)
            }
            .help("Glissez cette icône dans le Dock, à droite du trait de séparation")
    }
}

/// La fenêtre « Ajouter au Dock » : une grande icône à glisser.
struct AddToDockSheet: View {
    let document: FolderDoc
    let reveal: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("Ajouter « \(document.name) » au Dock").font(.headline)
            HStack(spacing: 20) {
                DraggableIcon(document: document, size: 96)
                Image(systemName: "arrow.right").font(.title).foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Glissez l'icône de gauche jusque dans le Dock.").fontWeight(.medium)
                    Text("Déposez-la à droite du trait de séparation, près de la Corbeille : c'est là que le Dock accepte les fichiers.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button("Montrer le fichier dans le Finder") { reveal() }
                    .buttonStyle(.link)
                    .help("Autre moyen : glisser le fichier depuis le Finder")
                Spacer()
                Button("Terminé") { close() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 460)
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    @State private var expanded: Set<String> = []
    @State private var addingToDock: FolderDoc?
    @State private var pickingIcon: String?

    private func tilde(_ url: URL) -> String { (url.path as NSString).abbreviatingWithTildeInPath }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                section("Dossiers") {
                    Text("Chaque dossier a son icône à poser dans le Dock : un clic dessus affiche ses derniers fichiers.")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(model.documents) { document in
                        folderRow(document)
                    }
                    Button("Ajouter un dossier…") { model.addFolder() }
                }
                section("Réglages par défaut") {
                    Text("Ils s'appliquent à tous les dossiers qui n'ont pas leurs propres réglages.")
                        .font(.callout).foregroundStyle(.secondary)
                    DisplayControls(settings: Binding(get: { model.defaults }, set: { model.setDefaults($0) }))
                    Text("Le panneau affiche autant de fichiers que la hauteur de l'écran le permet. Le nom reste toujours affiché pour les fichiers qui ne sont pas des images.")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                section("Captures d'écran de macOS") {
                    if model.capturesHere {
                        Label("Elles arrivent dans \(tilde(model.captureFolder)).", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        if model.canRestore {
                            Button("Rétablir l'ancien emplacement") { model.restoreLocation() }
                        }
                    } else {
                        Label("Elles vont ailleurs pour l'instant.", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Button("Les envoyer dans \(tilde(model.captureFolder))") { model.sendCapturesHere() }
                    }
                    if model.elsewhere {
                        Label("macOS est réglé pour envoyer les captures vers le presse-papiers ou une app, pas dans un fichier. Changez-le avec ⇧⌘5 > Options.",
                              systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Toggle("Afficher chaque nouveau fichier au-dessus de l'icône de son dossier", isOn: Binding(
                        get: { model.instant }, set: { model.setInstant($0) }))
                    Text("Capture d'écran ou téléchargement : le fichier reste quelques secondes, prêt à être glissé. La vignette flottante de macOS est coupée : elle retarde les captures d'environ 5 secondes.")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                section("Raccourci clavier") {
                    HStack {
                        Text("Ouvrir les captures")
                        Spacer()
                        Button(model.recording ? "Tapez le raccourci…" : (model.shortcut ?? "Aucun")) {
                            model.recording ? model.stopRecording() : model.recordShortcut()
                        }
                        .frame(minWidth: 130)
                        if model.shortcut != nil {
                            Button("Retirer") { model.clearShortcut() }
                        }
                    }
                    Text("Le panneau s'ouvre tout à droite de l'écran, même sans icône dans le Dock. Flèches pour parcourir, Entrée pour ouvrir, Espace pour Coup d'œil, ⌘C pour copier ; tapez du texte pour chercher un fichier.")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                section("Général") {
                    Toggle("Ouvrir SmartShot à l'ouverture de session", isOn: Binding(
                        get: { model.loginItem }, set: { model.setLoginItem($0) }))
                    Picker("Nouveau fichier et épingles", selection: Binding(
                        get: { model.activeScreen }, set: { model.setActiveScreen($0) })) {
                        Text("Sur l'écran où je travaille").tag(true)
                        Text("Toujours sur l'écran principal").tag(false)
                    }
                    Toggle("Installer automatiquement les mises à jour", isOn: Binding(
                        get: { model.autoUpdate }, set: { model.setAutoUpdate($0) }))
                    HStack {
                        Text("Version \(model.version)\(model.updateStatus.isEmpty ? "" : " — \(model.updateStatus)")")
                            .font(.callout).foregroundStyle(.secondary)
                        Spacer()
                        if model.updateAvailable != nil {
                            Button("Installer") { model.installUpdate() }
                        } else {
                            Button("Vérifier") { model.checkForUpdate() }
                        }
                    }
                }
                if let message = model.message {
                    Text(message).font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Spacer()
                    Button("Quitter SmartShot") { NSApp.terminate(nil) }
                }
            }
            .padding(22)
        }
        .frame(width: 560, height: 680)
        .onAppear { model.refresh() }
        .sheet(item: $addingToDock) { document in
            AddToDockSheet(document: document, reveal: { model.reveal(document) }, close: { addingToDock = nil })
        }
    }

    @ViewBuilder
    private func folderRow(_ document: FolderDoc) -> some View {
        let isExpanded = expanded.contains(document.id)
        let custom = model.custom[document.name]
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                DraggableIcon(document: document, size: 36)
                    .id("\(document.id)-\(model.iconVersion)")
                VStack(alignment: .leading, spacing: 1) {
                    Text(document.name).fontWeight(.medium)
                    Text(tilde(document.folder)).font(.caption).foregroundStyle(.secondary)
                        .lineLimit(1).truncationMode(.middle)
                }
                Spacer()
                Button("Ajouter au Dock") { addingToDock = document }
                Button("Icône") { pickingIcon = document.id }
                    .popover(isPresented: Binding(get: { pickingIcon == document.id },
                                                  set: { if !$0 { pickingIcon = nil } }),
                             arrowEdge: .bottom) {
                        IconPicker(current: document.icon,
                                   apply: { model.applyIcon($0, for: document) },
                                   chooseFile: { pickingIcon = nil; model.chooseIcon(for: document) },
                                   reset: { model.resetIcon(for: document) })
                    }
                Button {
                    if isExpanded { expanded.remove(document.id) } else { expanded.insert(document.id) }
                } label: {
                    Image(systemName: custom == nil ? "slider.horizontal.3" : "slider.horizontal.below.square.filled.and.square")
                }
                .help(custom == nil ? "Réglages de ce dossier (il suit les réglages par défaut)"
                                    : "Réglages de ce dossier (il a ses propres réglages)")
                Button(role: .destructive) { model.remove(document) } label: { Image(systemName: "trash") }
                    .help("Retirer ce dossier de SmartShot (ses fichiers ne sont pas touchés)")
            }
            if isExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Réglages propres à ce dossier", isOn: Binding(
                        get: { custom != nil },
                        // À l'activation, le dossier part des réglages par défaut du moment.
                        set: { model.setCustom($0 ? model.defaults : nil, for: document) }))
                    if let custom = custom {
                        DisplayControls(settings: Binding(get: { custom }, set: { model.setCustom($0, for: document) }))
                    } else {
                        Text("Ce dossier suit les réglages par défaut.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
                .padding(.leading, 46)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            content()
        }
    }
}
