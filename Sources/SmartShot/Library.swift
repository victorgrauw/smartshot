import AppKit
import SmartShotCore

/// Une icône du Dock : un document .smartshot qui désigne un dossier.
struct FolderDoc: Identifiable, Equatable {
    let url: URL
    let folder: URL

    var id: String { url.path }
    /// Nom affiché dans le Dock et en tête du panneau : celui du fichier.
    var name: String { url.deletingPathExtension().lastPathComponent }
    /// Icône du document (celle de SmartShot, ou l'icône personnalisée posée sur le fichier).
    var icon: NSImage { NSWorkspace.shared.icon(forFile: url.path) }
}

/// Les documents (un par dossier) et le suivi de chaque dossier.
final class Library {
    static let fileExtension = "smartshot"

    let directory: URL
    private let home = FileManager.default.homeDirectoryForCurrentUser
    private(set) var documents: [FolderDoc] = []
    private var stores: [String: FolderStore] = [:]
    /// Appelé une fois par dossier suivi, pour brancher ses notifications.
    var onStoreCreated: ((FolderStore) -> Void)?

    init() {
        directory = home.appendingPathComponent("Library/Application Support/SmartShot")
    }

    /// Le document créé à l'installation : les captures d'écran.
    var defaultDocument: URL { directory.appendingPathComponent("Captures.\(Self.fileExtension)") }
    var defaultFolder: URL { home.appendingPathComponent("Pictures/Screenshots") }

    func load() {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if document(at: defaultDocument) == nil, scan().isEmpty {
            try? FolderDocument.contents(folder: "~/Pictures/Screenshots").write(to: defaultDocument, options: .atomic)
        }
        documents = scan()
        documents.forEach { _ = store(for: $0.folder) }
    }

    private func scan() -> [FolderDoc] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return urls.filter { $0.pathExtension == Self.fileExtension }
            .compactMap(document(at:))
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Lit un document, où qu'il se trouve (on a pu le déplacer avant de le poser dans le Dock).
    func document(at url: URL) -> FolderDoc? {
        guard let data = try? Data(contentsOf: url), let folder = FolderDocument.folder(in: data, home: home) else {
            return nil
        }
        return FolderDoc(url: url, folder: folder)
    }

    func store(for folder: URL) -> FolderStore {
        if let store = stores[folder.path] { return store }
        let store = FolderStore(folder: folder)
        stores[folder.path] = store
        onStoreCreated?(store)
        store.start()
        return store
    }

    /// Premier document qui désigne ce dossier (pour savoir au-dessus de quelle icône afficher).
    func document(for folder: URL) -> FolderDoc? {
        documents.first { $0.folder.path == folder.path }
    }

    /// Crée le document d'un nouveau dossier. Renvoie nil si l'écriture échoue.
    func add(folder: URL) -> FolderDoc? {
        var name = folder.lastPathComponent
        var url = directory.appendingPathComponent("\(name).\(Self.fileExtension)")
        var suffix = 2
        while FileManager.default.fileExists(atPath: url.path) {
            name = "\(folder.lastPathComponent) \(suffix)"
            url = directory.appendingPathComponent("\(name).\(Self.fileExtension)")
            suffix += 1
        }
        let path = (folder.path as NSString).abbreviatingWithTildeInPath
        do {
            try FolderDocument.contents(folder: path).write(to: url, options: .atomic)
        } catch {
            Log.error("Document non créé pour \(folder.path) : \(error.localizedDescription)")
            return nil
        }
        documents = scan()
        _ = store(for: folder)
        return document(at: url)
    }

    func remove(_ document: FolderDoc) {
        try? FileManager.default.trashItem(at: document.url, resultingItemURL: nil)
        documents = scan()
    }
}
