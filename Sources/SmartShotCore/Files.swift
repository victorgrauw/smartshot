import Foundation

/// Un fichier du dossier surveillé.
public struct FileEntry: Equatable, Sendable {
    public let url: URL
    public let created: Date

    public init(url: URL, created: Date) {
        self.url = url
        self.created = created
    }
}

public enum FileLister {
    /// Fichiers visibles du dossier (sous-dossiers ignorés), du plus récent au plus ancien.
    public static func list(in folder: URL, limit: Int) -> [FileEntry] {
        let keys: [URLResourceKey] = [.creationDateKey, .isDirectoryKey]
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        let entries: [FileEntry] = urls.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: Set(keys)), values.isDirectory != true else {
                return nil
            }
            return FileEntry(url: url, created: values.creationDate ?? .distantPast)
        }
        return newestFirst(entries, limit: limit)
    }

    /// Tri par date de création décroissante ; à date égale, par nom décroissant (ordre stable).
    public static func newestFirst(_ entries: [FileEntry], limit: Int) -> [FileEntry] {
        let sorted = entries.sorted {
            $0.created != $1.created ? $0.created > $1.created : $0.url.lastPathComponent > $1.url.lastPathComponent
        }
        return Array(sorted.prefix(max(0, limit)))
    }
}

/// Repère une capture qui vient d'arriver dans le dossier.
public struct NewCaptureDetector {
    private var seen: Set<String>?
    /// Âge maximal d'un fichier pour qu'il compte comme « vient d'arriver ».
    public var window: TimeInterval = 20

    public init() {}

    /// Renvoie le fichier le plus récent jamais vu et créé il y a moins de `window` secondes.
    /// Le premier appel ne renvoie rien : il sert à connaître le contenu de départ.
    public mutating func newest(in entries: [FileEntry], now: Date) -> FileEntry? {
        let paths = Set(entries.map(\.url.path))
        defer { seen = (seen ?? []).union(paths) }
        guard let seen = seen else { return nil }
        return entries.first { !seen.contains($0.url.path) && now.timeIntervalSince($0.created) < window }
    }
}

/// Le document posé dans le Dock : il dit quel dossier afficher.
public enum FolderDocument {
    public static func contents(folder: String) -> Data {
        let json = try? JSONSerialization.data(withJSONObject: ["dossier": folder], options: [.prettyPrinted])
        return json ?? Data()
    }

    /// Dossier désigné par le document, ou nil s'il est illisible.
    public static func folder(in data: Data, home: URL) -> URL? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let path = object["dossier"] as? String, !path.isEmpty else { return nil }
        return expand(path, home: home)
    }

    /// Développe « ~ » et « ~/… » ; un chemin relatif est refusé.
    public static func expand(_ path: String, home: URL) -> URL? {
        if path == "~" { return home }
        if path.hasPrefix("~/") { return home.appendingPathComponent(String(path.dropFirst(2))).standardizedFileURL }
        guard path.hasPrefix("/") else { return nil }
        return URL(fileURLWithPath: path).standardizedFileURL
    }
}
