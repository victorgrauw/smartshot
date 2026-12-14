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
    @Published var showNames = false
    @Published var cardSize = 1
    @Published var fileCount = StripLayout.maxFiles
    @Published var previewSize = 2
    @Published var loginItem = false
    @Published var message: String?
    /// Change à chaque modification d'icône, pour forcer le rafraîchissement des lignes.
    @Published var iconVersion = 0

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
        showNames = UserDefaults.standard.bool(forKey: Prefs.showNames)
        cardSize = Prefs.cardSizeIndex
        fileCount = Prefs.wantedFileCount
        previewSize = Prefs.previewSizeIndex
        loginItem = LoginItem.isEnabled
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
        if let document = library.add(folder: folder) {
            message = nil
            refresh()
            reveal(document)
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

    func resetIcon(for document: FolderDoc) {
        setIcon(nil, for: document)
    }

    private func setIcon(_ image: NSImage?, for document: FolderDoc) {
        if NSWorkspace.shared.setIcon(image, forFile: document.url.path, options: []) {
            message = "Icône changée. Si le Dock garde l'ancienne, retirez l'icône du Dock puis glissez-la de nouveau."
        } else {
            message = "Impossible de changer l'icône."
        }
        iconVersion += 1
    }

    func remove(_ document: FolderDoc) {
        library.remove(document)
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

    func setShowNames(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: Prefs.showNames)
        refresh()
    }

    func set(_ value: Int, forKey key: String) {
        UserDefaults.standard.set(value, forKey: key)
        refresh()
    }

    func setLoginItem(_ on: Bool) {
        message = LoginItem.setEnabled(on)
        refresh()
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel

    private func tilde(_ url: URL) -> String { (url.path as NSString).abbreviatingWithTildeInPath }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            section("Dossiers") {
                Text("Chaque dossier a son icône. Glissez-la dans le Dock, à droite du trait de séparation : un clic dessus affiche les derniers fichiers du dossier.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(model.documents) { document in
                    HStack(spacing: 10) {
                        Image(nsImage: document.icon).resizable().frame(width: 32, height: 32)
                            .id("\(document.id)-\(model.iconVersion)")
                        VStack(alignment: .leading, spacing: 1) {
                            Text(document.name).fontWeight(.medium)
                            Text(tilde(document.folder)).font(.caption).foregroundStyle(.secondary)
                                .lineLimit(1).truncationMode(.middle)
                        }
                        Spacer()
                        Button("Montrer") { model.reveal(document) }
                            .help("Montre l'icône dans le Finder, pour la glisser dans le Dock")
                        Menu("Icône") {
                            Button("Choisir une image…") { model.chooseIcon(for: document) }
                            Button("Icône par défaut") { model.resetIcon(for: document) }
                        }
                        .fixedSize()
                        Button(role: .destructive) { model.remove(document) } label: { Image(systemName: "trash") }
                            .help("Retirer ce dossier de SmartShot (ses fichiers ne sont pas touchés)")
                    }
                }
                Button("Ajouter un dossier…") { model.addFolder() }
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
                Toggle("Afficher chaque nouvelle capture au-dessus de l'icône", isOn: Binding(
                    get: { model.instant }, set: { model.setInstant($0) }))
                Text("Elle reste quelques secondes, prête à être glissée. La vignette flottante de macOS est coupée : elle retarde le fichier d'environ 5 secondes.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            section("Affichage") {
                Picker("Taille des cartes", selection: Binding(
                    get: { model.cardSize }, set: { model.set($0, forKey: Prefs.cardSize) })) {
                    Text("Petite").tag(0)
                    Text("Moyenne").tag(1)
                    Text("Grande").tag(2)
                }
                .pickerStyle(.segmented)
                Stepper(value: Binding(get: { model.fileCount }, set: { model.set($0, forKey: Prefs.fileCount) }),
                        in: 1...StripLayout.maxFiles) {
                    Text("Nombre de fichiers affichés : \(model.fileCount)")
                }
                Text("Le panneau en affiche autant que la hauteur de l'écran le permet, sans dépasser ce nombre.")
                    .font(.callout).foregroundStyle(.secondary)
                Picker("Taille de l'aperçu au survol", selection: Binding(
                    get: { model.previewSize }, set: { model.set($0, forKey: Prefs.previewSize) })) {
                    Text("Moyen").tag(0)
                    Text("Grand").tag(1)
                    Text("Maximum").tag(2)
                }
                .pickerStyle(.segmented)
                Toggle("Afficher le nom des fichiers", isOn: Binding(
                    get: { model.showNames }, set: { model.setShowNames($0) }))
                Text("Le nom reste toujours affiché pour les fichiers qui ne sont pas des images.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            section("Général") {
                Toggle("Ouvrir SmartShot à l'ouverture de session", isOn: Binding(
                    get: { model.loginItem }, set: { model.setLoginItem($0) }))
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
        .frame(width: 520)
        .onAppear { model.refresh() }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            content()
        }
    }
}
