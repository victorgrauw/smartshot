import AppKit
import SmartShotCore

/// Clés de nos préférences.
enum Prefs {
    static let instant = "captureInstantanee"
    static let welcomed = "accueilVu"
    static let showNames = "afficherNoms"
    static let cardSize = "tailleCartes"
    static let fileCount = "fichiersEnAvant"
    static let previewSize = "tailleApercu"
    static let panelWidth = "largeurPanneau"
    static let showDates = "datesDansLaListe"
    static let oldLocation = "ancienEmplacement"
    static let oldThumbnail = "ancienneVignette"
}

/// Réglages d'affichage du panneau. Il y a des réglages par défaut, et chaque dossier
/// peut avoir les siens, qui les remplacent.
struct DisplaySettings: Equatable {
    var showNames = false
    /// Dans la liste, la date d'arrivée (« Hier 21:26 ») à la place du nom du fichier.
    var showDates = false
    /// 0 petite, 1 moyenne, 2 grande.
    var cardSize = 1
    /// Nombre de fichiers mis en avant : les plus récents, en grande vignette en bas du panneau.
    /// Les suivants vont dans la liste.
    var fileCount = StripLayout.defaultCards
    /// Aperçu au survol : 0 moyen, 1 grand, 2 maximum.
    var previewSize = 2
    /// Largeur du panneau, en points (sans ses marges).
    var panelWidth = Double(StripLayout.defaultWidth)

    var card: CGSize { StripLayout.cardSizes[min(max(cardSize, 0), StripLayout.cardSizes.count - 1)] }
    var previewFraction: CGFloat {
        PreviewPlacement.fractions[min(max(previewSize, 0), PreviewPlacement.fractions.count - 1)]
    }
    var wantedFileCount: Int { min(max(fileCount, 1), StripLayout.maxFiles) }

    private static func key(_ document: String) -> String { "reglages.\(document)" }

    static var defaults: DisplaySettings {
        get {
            let store = UserDefaults.standard
            var settings = DisplaySettings()
            settings.showNames = store.bool(forKey: Prefs.showNames)
            settings.cardSize = store.object(forKey: Prefs.cardSize) as? Int ?? settings.cardSize
            settings.fileCount = store.object(forKey: Prefs.fileCount) as? Int ?? settings.fileCount
            settings.previewSize = store.object(forKey: Prefs.previewSize) as? Int ?? settings.previewSize
            settings.panelWidth = store.object(forKey: Prefs.panelWidth) as? Double ?? settings.panelWidth
            settings.showDates = store.bool(forKey: Prefs.showDates)
            return settings
        }
        set {
            let store = UserDefaults.standard
            store.set(newValue.showNames, forKey: Prefs.showNames)
            store.set(newValue.cardSize, forKey: Prefs.cardSize)
            store.set(newValue.fileCount, forKey: Prefs.fileCount)
            store.set(newValue.previewSize, forKey: Prefs.previewSize)
            store.set(newValue.panelWidth, forKey: Prefs.panelWidth)
            store.set(newValue.showDates, forKey: Prefs.showDates)
        }
    }

    /// Réglages propres à un dossier (désigné par le nom de son document), nil s'il suit les réglages par défaut.
    static func custom(for document: String) -> DisplaySettings? {
        guard let values = UserDefaults.standard.dictionary(forKey: key(document)) else { return nil }
        var settings = DisplaySettings()
        settings.showNames = values["noms"] as? Bool ?? settings.showNames
        settings.cardSize = values["cartes"] as? Int ?? settings.cardSize
        settings.fileCount = values["enAvant"] as? Int ?? settings.fileCount
        settings.previewSize = values["apercu"] as? Int ?? settings.previewSize
        settings.panelWidth = values["largeur"] as? Double ?? settings.panelWidth
        settings.showDates = values["dates"] as? Bool ?? settings.showDates
        return settings
    }

    static func setCustom(_ settings: DisplaySettings?, for document: String) {
        guard let settings = settings else {
            UserDefaults.standard.removeObject(forKey: key(document))
            return
        }
        UserDefaults.standard.set(["noms": settings.showNames, "cartes": settings.cardSize,
                                   "enAvant": settings.fileCount, "apercu": settings.previewSize,
                                   "largeur": settings.panelWidth, "dates": settings.showDates],
                                  forKey: key(document))
    }

    static func resolved(for document: String) -> DisplaySettings { custom(for: document) ?? defaults }
}

/// Les réglages de capture d'écran de macOS (domaine com.apple.screencapture).
enum ScreenCapturePrefs {
    private static let domain = "com.apple.screencapture" as CFString

    private static func value(_ key: String) -> Any? {
        CFPreferencesAppSynchronize(domain)
        return CFPreferencesCopyAppValue(key as CFString, domain)
    }

    private static func set(_ key: String, _ value: CFPropertyList?) {
        CFPreferencesSetAppValue(key as CFString, value, domain)
        CFPreferencesAppSynchronize(domain)
    }

    /// Emplacement tel qu'écrit dans les préférences (peut commencer par « ~ »), nil = Bureau.
    static var location: String? { value("location") as? String }

    static var locationURL: URL? {
        location.flatMap { FolderDocument.expand($0, home: FileManager.default.homeDirectoryForCurrentUser) }
    }

    /// Vrai si les captures partent vers le presse-papiers, Aperçu, Mail… plutôt que dans un fichier.
    static var goesElsewhere: Bool {
        guard let target = value("target") as? String else { return false }
        return target != "file"
    }

    static var floatingThumbnail: Bool { (value("show-thumbnail") as? Bool) ?? true }

    static func pointsTo(_ folder: URL) -> Bool {
        locationURL?.resolvingSymlinksInPath().path == folder.resolvingSymlinksInPath().path
    }

    /// Envoie les captures dans `folder`, en gardant l'ancien réglage pour pouvoir le rétablir.
    static func sendCaptures(to folder: URL) {
        guard !pointsTo(folder) else { return }
        UserDefaults.standard.set(location ?? "", forKey: Prefs.oldLocation)
        set("location", folder.path as CFString)
        Log.info("Captures de macOS envoyées vers \(folder.path)")
    }

    static var canRestoreLocation: Bool { UserDefaults.standard.object(forKey: Prefs.oldLocation) != nil }

    static func restoreLocation() {
        guard let old = UserDefaults.standard.string(forKey: Prefs.oldLocation) else { return }
        set("location", old.isEmpty ? nil : old as CFString)
        UserDefaults.standard.removeObject(forKey: Prefs.oldLocation)
        Log.info("Emplacement des captures rétabli : \(old.isEmpty ? "Bureau" : old)")
    }

    /// Coupe ou rétablit la vignette flottante que macOS affiche après une capture.
    static func setFloatingThumbnail(_ on: Bool) {
        set("show-thumbnail", on ? kCFBooleanTrue : kCFBooleanFalse)
    }
}

/// Ouverture à la session par un LaunchAgent. Il lance l'app avec `--session`,
/// ce qui lui dit de rester discrète (pas de fenêtre de réglages).
enum LoginItem {
    static let label = "fr.grauw.smartshot"
    static let quietArgument = "--session"

    private static var agentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }

    private static var appPath: String {
        Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main.bundlePath : "/Applications/SmartShot.app"
    }

    static var isEnabled: Bool { FileManager.default.fileExists(atPath: agentURL.path) }

    /// Renvoie un message d'erreur, ou nil si tout s'est bien passé.
    static func setEnabled(_ on: Bool) -> String? {
        guard on else {
            try? FileManager.default.removeItem(at: agentURL)
            return isEnabled ? "Impossible de retirer l'ouverture à la session." : nil
        }
        let plist: [String: Any] = [
            "Label": label,
            "ProgramArguments": ["/usr/bin/open", "-g", "-a", appPath, "--args", quietArgument],
            "RunAtLoad": true,
        ]
        do {
            try FileManager.default.createDirectory(at: agentURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: agentURL, options: .atomic)
            return nil
        } catch {
            return "Impossible d'activer l'ouverture à la session : \(error.localizedDescription)"
        }
    }
}
