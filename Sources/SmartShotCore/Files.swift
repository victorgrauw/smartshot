import Foundation

/// Un fichier (ou un sous-dossier) du dossier surveillé.
public struct FileEntry: Equatable, Sendable {
    public let url: URL
    public let created: Date
    /// Date d'arrivée dans le dossier ; à défaut, la date de création.
    public let added: Date

    public init(url: URL, created: Date, added: Date? = nil) {
        self.url = url
        self.created = created
        self.added = added ?? created
    }
}

public enum FileLister {
    /// Fichiers temporaires des navigateurs pendant un téléchargement : on attend le fichier final.
    public static let partialExtensions: Set<String> = ["crdownload", "download", "part", "partial", "opdownload", "tmp"]

    /// Éléments visibles du dossier, du plus récemment arrivé au plus ancien.
    /// Sont écartés les téléchargements en cours et les fichiers vides (Firefox en pose un en attendant).
    public static func list(in folder: URL, limit: Int) -> [FileEntry] {
        let keys: [URLResourceKey] = [.creationDateKey, .addedToDirectoryDateKey, .isDirectoryKey, .fileSizeKey]
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        let entries: [FileEntry] = urls.compactMap { url in
            guard !partialExtensions.contains(url.pathExtension.lowercased()),
                  let values = try? url.resourceValues(forKeys: Set(keys)) else { return nil }
            if values.isDirectory != true, values.fileSize == 0 { return nil }
            let created = values.creationDate ?? .distantPast
            return FileEntry(url: url, created: created, added: values.addedToDirectoryDate)
        }
        return newestFirst(entries, limit: limit)
    }

    /// Tri par date d'arrivée dans le dossier, comme les piles du Dock. Les fichiers arrivés dans les
    /// mêmes 5 secondes (un déplacement en bloc) sont départagés par leur date de création, puis leur nom.
    public static func newestFirst(_ entries: [FileEntry], limit: Int) -> [FileEntry] {
        func batch(_ entry: FileEntry) -> Double { (entry.added.timeIntervalSince1970 / 5).rounded(.down) }
        let sorted = entries.sorted {
            if batch($0) != batch($1) { return batch($0) > batch($1) }
            if $0.created != $1.created { return $0.created > $1.created }
            return $0.url.lastPathComponent > $1.url.lastPathComponent
        }
        return Array(sorted.prefix(max(0, limit)))
    }
}

/// Repère un fichier qui vient d'arriver dans le dossier.
public struct NewCaptureDetector {
    private var seen: Set<String>?
    /// Au-delà de cet âge, un fichier jamais vu ne compte plus comme « vient d'arriver ».
    /// Large, car un téléchargement long garde la date de son début.
    public var window: TimeInterval = 3600

    public init() {}

    /// Renvoie le premier fichier de la liste s'il n'a jamais été vu et qu'il est récent.
    /// Le premier appel ne renvoie rien : il sert à connaître le contenu de départ.
    public mutating func newest(in entries: [FileEntry], now: Date) -> FileEntry? {
        let paths = Set(entries.map(\.url.path))
        defer { seen = (seen ?? []).union(paths) }
        guard let seen = seen, let first = entries.first, !seen.contains(first.url.path),
              now.timeIntervalSince(first.added) < window else { return nil }
        return first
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
