import AppKit
import SmartShotCore

/// Mise à jour : regarde la dernière version publiée sur GitHub et l'installe à la place de l'app.
final class Updater {
    static let shared = Updater()
    static let autoKey = "majAutomatique"
    private static let api = URL(string: "https://api.github.com/repos/victorgrauw/smartshot/releases/latest")!
    private static let archive = "https://github.com/victorgrauw/smartshot/releases/latest/download/SmartShot.zip"

    /// Numéro de la version publiée, si elle est plus récente que celle-ci.
    private(set) var available: String?
    /// Résultat de la dernière vérification, pour les réglages.
    private(set) var status = ""
    var onChange: (() -> Void)?
    private var timer: Timer?

    var current: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0" }

    /// Vérifier et installer sans rien demander (activé par défaut).
    static var automatic: Bool {
        get { UserDefaults.standard.object(forKey: autoKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: autoKey) }
    }

    func start() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in
            if Self.automatic { self?.check(installing: true) }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 24 * 3600, repeats: true) { [weak self] _ in
            if Self.automatic { self?.check(installing: true) }
        }
    }

    func check(installing: Bool) {
        var request = URLRequest(url: Self.api, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("SmartShot", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { [weak self] data, response, _ in
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            let object = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            let tag = object?["tag_name"] as? String
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let tag = tag, code == 200 {
                    let newer = Version.isNewer(tag, than: self.current)
                    self.available = newer ? tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV")) : nil
                    self.status = newer ? "Version \(self.available ?? "") disponible." : "SmartShot est à jour."
                    if newer && installing { self.install() }
                } else {
                    self.available = nil
                    self.status = code == 404 ? "Aucune version publiée pour l'instant." : "Vérification impossible."
                }
                self.onChange?()
            }
        }.resume()
    }

    /// Télécharge la version publiée, vérifie que c'est bien SmartShot, remplace l'app et la relance.
    /// Le travail est fait par un script détaché, puisqu'il doit fermer l'app.
    func install(from source: String? = nil) {
        let destination = Bundle.main.bundlePath
        guard destination.hasSuffix(".app") else {
            status = "Mise à jour impossible : l'app n'est pas lancée depuis son dossier."
            onChange?()
            return
        }
        let script = """
        set -euo pipefail
        TMP="$(mktemp -d)"
        trap 'rm -rf "$TMP"' EXIT
        curl -fsSL -o "$TMP/SmartShot.zip" "$1"
        ditto -x -k "$TMP/SmartShot.zip" "$TMP"
        test -x "$TMP/SmartShot.app/Contents/MacOS/SmartShot"
        codesign --verify --strict "$TMP/SmartShot.app"
        test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$TMP/SmartShot.app/Contents/Info.plist")" = "fr.grauw.smartshot"
        pkill -TERM -x SmartShot 2>/dev/null || true
        sleep 1
        rm -rf "$2.ancienne"
        mv "$2" "$2.ancienne"
        if ditto "$TMP/SmartShot.app" "$2"; then rm -rf "$2.ancienne"; else rm -rf "$2"; mv "$2.ancienne" "$2"; fi
        xattr -dr com.apple.quarantine "$2" 2>/dev/null || true
        /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$2" || true
        open "$2" --args --session
        """
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("smartshot-maj-\(UUID().uuidString).sh")
        do {
            try script.write(to: file, atomically: true, encoding: .utf8)
        } catch {
            status = "Mise à jour impossible : \(error.localizedDescription)"
            onChange?()
            return
        }
        let log = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/SmartShot-maj.log").path
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        // nohup et « & » : le script survit à la fermeture de l'app.
        process.arguments = ["-c", "nohup /bin/bash \"$0\" \"$1\" \"$2\" > \"$3\" 2>&1 &",
                             file.path, source ?? Self.archive, destination, log]
        Log.info("Mise à jour vers \(available ?? "la version publiée")")
        status = "Installation de la mise à jour…"
        onChange?()
        try? process.run()
    }
}
