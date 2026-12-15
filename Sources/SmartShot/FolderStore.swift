import AppKit
import ImageIO
import QuickLookThumbnailing
import SmartShotCore

enum Thumbnailer {
    /// Vignette d'une image, décodée à la taille demandée. nil si le fichier n'est pas une image.
    static func cgImage(_ url: URL, maxPixel: CGFloat) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    static func pixelSize(_ url: URL) -> NSSize? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? CGFloat,
              let height = props[kCGImagePropertyPixelHeight] as? CGFloat else { return nil }
        return NSSize(width: width, height: height)
    }

    /// Vignette Coup d'œil pour ce qui n'est pas une image (PDF, vidéo…). nil si le système n'en a pas.
    /// Bloquant : à appeler hors du fil principal.
    static func quickLook(_ url: URL, size: CGSize = CGSize(width: 248, height: 162), scale: CGFloat = 2,
                          timeout: TimeInterval = 2) -> CGImage? {
        let request = QLThumbnailGenerator.Request(fileAt: url, size: size, scale: scale,
                                                   representationTypes: .thumbnail)
        let done = DispatchSemaphore(value: 0)
        var result: CGImage?
        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
            result = representation?.cgImage
            done.signal()
        }
        _ = done.wait(timeout: .now() + timeout)
        return result
    }
}

/// Vignette gardée en mémoire pour un fichier.
enum CachedThumb {
    case image(CGImage)
    case quickLook(CGImage)
    case none
}

/// Ce que le panneau affiche pour un fichier.
struct FanItem {
    let url: URL
    let image: NSImage
    let kind: Kind

    enum Kind {
        /// Image décodée directement : aperçu à sa taille réelle.
        case image
        /// Document dont Coup d'œil sait faire un aperçu (PDF, vidéo, document Office, texte…).
        case document
        /// Rien à montrer que l'icône du système (archive, dossier, app…).
        case icon
    }

    /// Faux pour tout ce qui n'est pas une image : le nom est alors toujours affiché.
    var isImage: Bool { kind == .image }
    /// Vrai si un aperçu en grand existe au survol.
    var hasPreview: Bool { kind != .icon }
}

/// Tient à jour la liste des derniers fichiers du dossier et leurs vignettes,
/// pour que le panneau s'ouvre sans rien calculer.
final class FolderStore {
    let folder: URL
    private(set) var items: [FanItem] = []
    var onChange: (() -> Void)?
    var onNewCapture: ((FanItem) -> Void)?

    private var source: DispatchSourceFileSystemObject?
    private var pending: DispatchWorkItem?
    private var cache: [String: CachedThumb] = [:]
    private var detector = NewCaptureDetector()
    private let queue = DispatchQueue(label: "fr.grauw.smartshot.dossier", qos: .userInitiated)

    init(folder: URL) {
        self.folder = folder
    }

    func start() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        watch()
        reload()
    }

    /// À appeler à chaque ouverture : rattrape un dossier supprimé puis recréé, et rafraîchit la liste.
    func refresh() {
        if source == nil || !FileManager.default.fileExists(atPath: folder.path) {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            watch()
        }
        reload()
    }

    private func watch() {
        source?.cancel()
        source = nil
        let descriptor = open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else {
            Log.error("Impossible de surveiller \(folder.path)")
            return
        }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: [.write, .rename, .delete], queue: .main)
        source.setEventHandler { [weak self] in
            guard let self = self else { return }
            if source.data.contains(.delete) || source.data.contains(.rename) {
                // Le dossier lui-même a bougé : on repart d'une surveillance neuve.
                self.source?.cancel()
                self.source = nil
            }
            self.scheduleReload()
        }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        self.source = source
    }

    private func scheduleReload() {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.reload() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
    }

    private func reload() {
        let folder = self.folder
        let known = cache
        queue.async { [weak self] in
            let entries = FileLister.list(in: folder, limit: StripLayout.maxListed)
            var images: [String: CachedThumb] = [:]
            for entry in entries {
                if let cached = known[entry.url.path] {
                    images[entry.url.path] = cached
                } else if let image = Thumbnailer.cgImage(entry.url, maxPixel: 420) {
                    images[entry.url.path] = .image(image)
                } else if let image = Thumbnailer.quickLook(entry.url) {
                    images[entry.url.path] = .quickLook(image)
                } else {
                    images[entry.url.path] = CachedThumb.none
                }
            }
            DispatchQueue.main.async { self?.publish(entries, images) }
        }
    }

    private func publish(_ entries: [FileEntry], _ images: [String: CachedThumb]) {
        cache = images
        let previous = items.map(\.url)
        items = entries.map { entry in
            switch images[entry.url.path] {
            case .image(let cg):
                return FanItem(url: entry.url, image: NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height)),
                               kind: .image)
            case .quickLook(let cg):
                return FanItem(url: entry.url, image: NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height)),
                               kind: .document)
            default:
                return FanItem(url: entry.url, image: NSWorkspace.shared.icon(forFile: entry.url.path), kind: .icon)
            }
        }
        let fresh = detector.newest(in: entries, now: Date())
        if items.map(\.url) != previous { onChange?() }
        if let fresh = fresh, let item = items.first(where: { $0.url == fresh.url }) {
            onNewCapture?(item)
        }
    }
}
