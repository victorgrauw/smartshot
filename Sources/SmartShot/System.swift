import AppKit
import SmartShotCore

/// Clés de nos préférences.
enum Prefs {
    static let instant = "captureInstantanee"
    static let welcomed = "accueilVu"
    static let showNames = "afficherNoms"
    static let oldLocation = "ancienEmplacement"
    static let oldThumbnail = "ancienneVignette"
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
