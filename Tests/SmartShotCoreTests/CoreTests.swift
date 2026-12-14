import CoreGraphics
import Foundation
import Testing
@testable import SmartShotCore

private func entry(_ name: String, _ time: TimeInterval) -> FileEntry {
    FileEntry(url: URL(fileURLWithPath: "/tmp/\(name)"), created: Date(timeIntervalSince1970: time))
}

@Test func triDuPlusRecentAuPlusAncien() {
    let sorted = FileLister.newestFirst([entry("a", 10), entry("c", 30), entry("b", 20)], limit: 2)
    #expect(sorted.map(\.url.lastPathComponent) == ["c", "b"])
}

@Test func listeIgnoreSousDossiersEtFichiersCaches() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder.appendingPathComponent("sous"), withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    try Data().write(to: folder.appendingPathComponent("a.png"))
    try Data().write(to: folder.appendingPathComponent(".cache.png"))
    #expect(FileLister.list(in: folder, limit: 10).map(\.url.lastPathComponent) == ["a.png"])
    #expect(FileLister.list(in: folder.appendingPathComponent("absent"), limit: 10).isEmpty)
}

@Test func nouvelleCaptureDetectee() {
    var detector = NewCaptureDetector()
    let now = Date(timeIntervalSince1970: 1000)
    #expect(detector.newest(in: [entry("a", 995)], now: now) == nil) // premier passage : état de départ
    #expect(detector.newest(in: [entry("a", 995)], now: now) == nil)
    #expect(detector.newest(in: [entry("b", 999), entry("a", 995)], now: now)?.url.lastPathComponent == "b")
    #expect(detector.newest(in: [entry("b", 999), entry("a", 995)], now: now) == nil) // déjà vue
    #expect(detector.newest(in: [entry("vieux", 100), entry("b", 999)], now: now) == nil) // fichier ancien déplacé
}

@Test func documentLuEtChemins() {
    let home = URL(fileURLWithPath: "/Users/test")
    let data = FolderDocument.contents(folder: "~/Pictures/Screenshots")
    #expect(FolderDocument.folder(in: data, home: home)?.path == "/Users/test/Pictures/Screenshots")
    #expect(FolderDocument.folder(in: Data("{}".utf8), home: home) == nil)
    #expect(FolderDocument.expand("relatif", home: home) == nil)
    #expect(FolderDocument.expand("/tmp/x", home: home)?.path == "/tmp/x")
}

@Test func cartesEtBoutonSousLaSouris() {
    let layout = StripLayout(count: 4, captions: false, folderButton: true)
    #expect(layout.hit(at: CGPoint(x: layout.cardFrame(0).midX, y: layout.cardFrame(0).midY)) == .card(0))
    #expect(layout.hit(at: CGPoint(x: layout.cardFrame(3).midX, y: layout.cardFrame(3).midY)) == .card(3))
    #expect(layout.hit(at: CGPoint(x: layout.folderButtonFrame.midX, y: layout.folderButtonFrame.midY)) == .folderButton)
    #expect(layout.hit(at: CGPoint(x: 2, y: 2)) == nil)
    #expect(layout.cardFrame(3).maxX <= layout.size.width - StripLayout.padding)
    // La plus récente (indice 0) est à gauche.
    #expect(layout.cardFrame(0).minX < layout.cardFrame(1).minX)
}

@Test func panneauSansBoutonNiCartes() {
    let single = StripLayout(count: 1, captions: false, folderButton: false)
    #expect(single.size.width == StripLayout.card.width + StripLayout.padding * 2)
    #expect(single.hit(at: CGPoint(x: single.folderButtonFrame.midX, y: single.folderButtonFrame.midY)) == nil)
    let empty = StripLayout(count: 0, captions: false, folderButton: true)
    #expect(empty.size.width >= 330)
    let named = StripLayout(count: 2, captions: true, folderButton: true)
    #expect(named.size.height == StripLayout(count: 2, captions: false, folderButton: true).size.height + StripLayout.captionHeight)
    #expect(named.captionFrame(0).maxY <= named.cardFrame(0).minY)
}

@Test func nombreDeFichiersSelonLEcran() {
    #expect(StripLayout.filesFitting(screenWidth: 1920) == 9)
    #expect(StripLayout.filesFitting(screenWidth: 1512) == 7)
    #expect(StripLayout.filesFitting(screenWidth: 5000) == 10)
    #expect(StripLayout.filesFitting(screenWidth: 400) == 3)
}

@Test func panneauCentreEtBorne() {
    let layout = StripLayout(count: 5, captions: false, folderButton: true)
    let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    #expect(layout.origin(anchor: CGPoint(x: 1000, y: 70), screen: screen).x == 1000 - layout.size.width / 2)
    #expect(layout.origin(anchor: CGPoint(x: 1900, y: 70), screen: screen).x == 1920 - layout.size.width - 8)
    #expect(layout.origin(anchor: CGPoint(x: 5, y: 70), screen: screen).x == 8)
}

@Test func ancrageSurLeDock() {
    let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    #expect(DockAnchor.resolve(mouse: CGPoint(x: 1370, y: 22), screen: screen, tileSize: 46, last: nil)
        == CGPoint(x: 1370, y: 70))
    #expect(DockAnchor.resolve(mouse: CGPoint(x: 300, y: 600), screen: screen, tileSize: 46,
                               last: CGPoint(x: 1370, y: 70)).x == 1370)
    #expect(DockAnchor.resolve(mouse: CGPoint(x: 300, y: 600), screen: screen, tileSize: 46, last: nil).x == 960)
}

@Test func apercuAuDessusDuPanneau() throws {
    let visible = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    let panel = CGRect(x: 900, y: 70, width: 900, height: 190)
    let frame = try #require(PreviewPlacement.frame(natural: CGSize(width: 3000, height: 2000), panel: panel, visible: visible))
    #expect(frame.minY >= panel.maxY + PreviewPlacement.gap - 1)
    #expect(frame.maxY <= visible.maxY - PreviewPlacement.margin + 1)
    #expect(frame.maxX <= visible.maxX - PreviewPlacement.margin + 1)
    let small = try #require(PreviewPlacement.frame(natural: CGSize(width: 200, height: 100), panel: panel, visible: visible))
    #expect(small.width == 200) // jamais agrandie
    #expect(abs(small.midX - panel.midX) <= 1) // centrée sur le panneau
    #expect(PreviewPlacement.frame(natural: CGSize(width: 200, height: 100), panel: panel,
                                   visible: CGRect(x: 0, y: 0, width: 1920, height: 380)) == nil)
}
