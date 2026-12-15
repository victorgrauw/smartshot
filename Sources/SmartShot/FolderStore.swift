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

    /// Taille réelle d'une image, en points, comme Aperçu l'affiche à 100 % : un pixel par point, sauf si
    /// le fichier annonce une résolution (une capture d'écran Retina, à 144 points par pouce, fait la moitié
    /// de ses pixels, soit sa taille à l'écran au moment de la capture).
    static func pointSize(_ url: URL) -> NSSize? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? CGFloat,
              let height = props[kCGImagePropertyPixelHeight] as? CGFloat else { return nil }
        let dpiX = (props[kCGImagePropertyDPIWidth] as? CGFloat).flatMap { $0 >= 72 ? $0 : nil } ?? 72
        let dpiY = (props[kCGImagePropertyDPIHeight] as? CGFloat).flatMap { $0 >= 72 ? $0 : nil } ?? 72
        // Les côtés échangés par l'orientation (photo prise en portrait).
        let turned = ((props[kCGImagePropertyOrientation] as? Int) ?? 1) >= 5
        let size = NSSize(width: width * 72 / dpiX, height: height * 72 / dpiY)
        return turned ? NSSize(width: size.height, height: size.width) : size
    }

    /// Première page d'un PDF, dessinée à la taille demandée. nil si ce n'est pas un PDF lisible
    /// (protégé par mot de passe, par exemple).
    static func pdfPage(_ url: URL, maxPixel: CGFloat) -> CGImage? {
        guard url.pathExtension.lowercased() == "pdf", let document = CGPDFDocument(url as CFURL),
              document.isUnlocked, let page = document.page(at: 1) else { return nil }
        var size = page.getBoxRect(.cropBox).size
        if page.rotationAngle % 180 != 0 { size = CGSize(width: size.height, height: size.width) }
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = maxPixel / max(size.width, size.height)
        let width = max(1, Int(size.width * scale)), height = max(1, Int(size.height * scale))
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let target = CGRect(x: 0, y: 0, width: width, height: height)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(target)
        context.interpolationQuality = .high
        // La transformation de la page ne l'agrandit jamais : on agrandit d'abord, puis on place la page
        // dans sa taille d'origine.
        context.scaleBy(x: scale, y: scale)
        context.concatenate(page.getDrawingTransform(.cropBox, rect: CGRect(origin: .zero, size: size),
                                                     rotate: 0, preserveAspectRatio: true))
        context.drawPDFPage(page)
        return context.makeImage()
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
    /// Date d'arrivée dans le dossier.
    var date = Date.distantPast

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
    /// Vignettes gardées, avec leur taille : grande pour les fichiers qui peuvent être en carte.
    private var cache: [String: (thumb: CachedThumb, large: Bool)] = [:]
    /// Nombre de fichiers montrés ; il grandit quand on défile jusqu'aux plus anciens.
    private var limit = StripLayout.maxListed
    /// Recherche en cours sur le nom des fichiers (vide : tout le dossier).
    private(set) var query = ""
    /// Vrai s'il reste des fichiers plus anciens à charger.
    private(set) var hasMore = false
    private var loading = false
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

    /// Charge une tranche de fichiers plus anciens.
    func loadMore() {
        guard hasMore, !loading else { return }
        limit += StripLayout.maxListed
        reload()
    }

    /// Filtre la liste par nom, dans tout le dossier.
    func search(_ text: String) {
        guard text != query else { return }
        query = text
        limit = StripLayout.maxListed
        reload()
    }

    /// À la fermeture du panneau : retour aux derniers fichiers, sans recherche.
    func resetView() {
        guard limit != StripLayout.maxListed || !query.isEmpty else { return }
        limit = StripLayout.maxListed
        query = ""
        reload()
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
        let limit = self.limit
        let query = self.query
        loading = true
        queue.async { [weak self] in
            let all = FileLister.list(in: folder, limit: .max)
            // Les nouveaux fichiers se guettent sur le dossier entier, quelle que soit la recherche.
            let recent = Array(all.prefix(StripLayout.maxListed))
            let matching = query.isEmpty ? all : all.filter { FileLister.matches($0.url.lastPathComponent, query: query) }
            let entries = Array(matching.prefix(limit))
            var images: [String: (thumb: CachedThumb, large: Bool)] = [:]
            for (index, entry) in entries.enumerated() {
                // Grande vignette pour ce qui peut être en carte, petite pour les lignes de la liste.
                let large = index < StripLayout.maxFiles
                let pixels: CGFloat = large ? 420 : 96
                if let cached = known[entry.url.path], cached.large || !large {
                    images[entry.url.path] = cached
                } else if let page = Thumbnailer.pdfPage(entry.url, maxPixel: pixels) {
                    // Avant le décodage d'image, qui lirait un PDF comme une petite image de 72 points par pouce.
                    images[entry.url.path] = (.quickLook(page), large)
                } else if let image = Thumbnailer.cgImage(entry.url, maxPixel: pixels) {
                    images[entry.url.path] = (.image(image), large)
                } else if let image = Thumbnailer.quickLook(entry.url, size: CGSize(width: pixels / 2, height: pixels / 2)) {
                    images[entry.url.path] = (.quickLook(image), large)
                } else {
                    images[entry.url.path] = (CachedThumb.none, large)
                }
            }
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.loading = false
                // Une recherche ou une tranche demandée entre-temps : ce résultat est déjà dépassé.
                guard query == self.query, limit == self.limit else { return }
                self.publish(entries, images, recent: recent, hasMore: matching.count > limit)
            }
        }
    }

    private func publish(_ entries: [FileEntry], _ images: [String: (thumb: CachedThumb, large: Bool)],
                         recent: [FileEntry], hasMore: Bool) {
        cache = images
        self.hasMore = hasMore
        let previous = items.map(\.url)
        items = entries.map { entry in
            switch images[entry.url.path]?.thumb {
            case .image(let cg):
                return FanItem(url: entry.url, image: NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height)),
                               kind: .image, date: entry.added)
            case .quickLook(let cg):
                return FanItem(url: entry.url, image: NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height)),
                               kind: .document, date: entry.added)
            default:
                return FanItem(url: entry.url, image: NSWorkspace.shared.icon(forFile: entry.url.path), kind: .icon,
                               date: entry.added)
            }
        }
        let fresh = detector.newest(in: recent, now: Date())
        if items.map(\.url) != previous { onChange?() }
        if let fresh = fresh, query.isEmpty, let item = items.first(where: { $0.url == fresh.url }) {
            onNewCapture?(item)
        }
    }
}
