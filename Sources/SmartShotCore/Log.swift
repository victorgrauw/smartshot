import Foundation
import os

/// Journal partagé : os.Logger (sous-système fr.grauw.smartshot) et ajout dans ~/Library/Logs/SmartShot.log.
public enum Log {
    public static let subsystem = "fr.grauw.smartshot"
    private static let logger = Logger(subsystem: subsystem, category: "app")
    private static let lock = NSLock()
    private static var _fileURL: URL? = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/SmartShot.log")

    /// Fichier où chaque ligne est ajoutée ; nil pour ne rien écrire sur disque (tests).
    public static var fileURL: URL? {
        get { lock.lock(); defer { lock.unlock() }; return _fileURL }
        set { lock.lock(); _fileURL = newValue; lock.unlock() }
    }

    public static func info(_ message: String) {
        logger.info("\(message, privacy: .public)")
        append("INFO", message)
    }

    public static func error(_ message: String) {
        logger.error("\(message, privacy: .public)")
        append("ERREUR", message)
    }

    private static func append(_ level: String, _ message: String) {
        lock.lock(); defer { lock.unlock() }
        guard let url = _fileURL else { return }
        write(level, message, to: url)
    }

    /// Ajoute une ligne horodatée à la fin de `url` (créé au besoin).
    static func write(_ level: String, _ message: String, to url: URL) {
        let stamp = ISO8601DateFormatter().string(from: Date())
        guard let data = "\(stamp) [\(level)] \(message)\n".data(using: .utf8) else { return }
        let fm = FileManager.default
        if !fm.fileExists(atPath: url.path) {
            try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            fm.createFile(atPath: url.path, contents: nil)
        }
        guard let handle = try? FileHandle(forWritingTo: url) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: data)
    }
}
