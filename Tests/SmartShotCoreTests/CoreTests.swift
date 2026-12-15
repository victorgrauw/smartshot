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

@Test func triParDateDArriveePuisDeCreation() {
    func moved(_ name: String, created: TimeInterval, added: TimeInterval) -> FileEntry {
        FileEntry(url: URL(fileURLWithPath: "/tmp/\(name)"), created: Date(timeIntervalSince1970: created),
                  added: Date(timeIntervalSince1970: added))
    }
    // Un vieux fichier qui vient d'arriver passe devant ; un déplacement en bloc garde l'ordre de création.
    let sorted = FileLister.newestFirst([
        moved("bloc-ancien", created: 100, added: 5001.2),
        moved("bloc-recent", created: 900, added: 5001.1),
        moved("deja-la", created: 4000, added: 4000),
        moved("vieux-telecharge", created: 50, added: 6000),
    ], limit: 10)
    #expect(sorted.map(\.url.lastPathComponent) == ["vieux-telecharge", "bloc-recent", "bloc-ancien", "deja-la"])
}

@Test func listeEcarteCachesVidesEtTelechargementsEnCours() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder.appendingPathComponent("sous"), withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    try Data("x".utf8).write(to: folder.appendingPathComponent("a.png"))
    try Data("x".utf8).write(to: folder.appendingPathComponent(".cache.png"))
    try Data("x".utf8).write(to: folder.appendingPathComponent("film.mp4.crdownload"))
    try Data("x".utf8).write(to: folder.appendingPathComponent("doc.pdf.part"))
    try Data().write(to: folder.appendingPathComponent("doc.pdf")) // place réservée, encore vide
    #expect(Set(FileLister.list(in: folder, limit: 10).map(\.url.lastPathComponent)) == ["a.png", "sous"])
    #expect(FileLister.list(in: folder.appendingPathComponent("absent"), limit: 10).isEmpty)
}

@Test func nouveauFichierDetecte() {
    var detector = NewCaptureDetector()
    let now = Date(timeIntervalSince1970: 10_000)
    #expect(detector.newest(in: [entry("a", 9_995)], now: now) == nil) // premier passage : état de départ
    #expect(detector.newest(in: [entry("a", 9_995)], now: now) == nil)
    #expect(detector.newest(in: [entry("b", 9_999), entry("a", 9_995)], now: now)?.url.lastPathComponent == "b")
    #expect(detector.newest(in: [entry("b", 9_999), entry("a", 9_995)], now: now) == nil) // déjà vu
    // Téléchargement long : commencé il y a 10 minutes, il compte encore.
    #expect(detector.newest(in: [entry("long", 9_400), entry("b", 9_999)], now: now)?.url.lastPathComponent == "long")
    // Un fichier jamais vu mais qui n'est pas en tête, ou trop ancien, ne compte pas.
    #expect(detector.newest(in: [entry("long", 9_400), entry("autre", 9_998)], now: now) == nil)
    #expect(detector.newest(in: [entry("vieux", 100)], now: now) == nil)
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
    #expect(layout.hit(at: CGPoint(x: layout.settingsButtonFrame.midX, y: layout.settingsButtonFrame.midY)) == .settingsButton)
    #expect(layout.settingsButtonFrame.maxX <= layout.folderButtonFrame.minX)
    #expect(layout.hit(at: CGPoint(x: 2, y: 2)) == nil)
    // Colonne : la plus récente (indice 0) en bas, l'en-tête au-dessus de la plus ancienne.
    #expect(layout.cardFrame(0).minY < layout.cardFrame(1).minY)
    #expect(layout.cardFrame(0).minX == layout.cardFrame(3).minX)
    #expect(layout.headerFrame.minY >= layout.cardFrame(3).maxY)
    #expect(layout.size.width == layout.card.width + StripLayout.padding * 2)
}

@Test func panneauSansBoutonVideOuAvecNoms() {
    let single = StripLayout(count: 1, captions: false, folderButton: false)
    #expect(single.hit(at: CGPoint(x: single.folderButtonFrame.midX, y: single.folderButtonFrame.midY)) == nil)
    let empty = StripLayout(count: 0, captions: false, folderButton: true)
    #expect(empty.size.height == single.size.height)
    let named = StripLayout(count: 2, captions: true, folderButton: true)
    let plain = StripLayout(count: 2, captions: false, folderButton: true)
    #expect(named.size.height == plain.size.height + StripLayout.captionHeight * 2)
    #expect(named.captionFrame(1).maxY <= named.cardFrame(1).minY + 2)
    #expect(named.captionFrame(1).minY >= named.cardFrame(0).maxY)
    let large = StripLayout(count: 2, card: StripLayout.cardSizes[2], captions: false, folderButton: true)
    #expect(large.size.width > plain.size.width)
}

@Test func nombreDeFichiersSelonLEcranEtLeReglage() {
    let medium = StripLayout.cardSizes[1]
    #expect(StripLayout.filesFitting(height: 973, card: medium, captions: false, wanted: 15) == 7)
    #expect(StripLayout.filesFitting(height: 973, card: medium, captions: false, wanted: 5) == 5)
    #expect(StripLayout.filesFitting(height: 973, card: StripLayout.cardSizes[0], captions: false, wanted: 15) == 9)
    #expect(StripLayout.filesFitting(height: 5000, card: medium, captions: false, wanted: 99) == StripLayout.maxFiles)
    #expect(StripLayout.filesFitting(height: 100, card: medium, captions: false, wanted: 8) == 1)
    // Le panneau obtenu tient dans la hauteur donnée.
    #expect(StripLayout(count: 7, card: medium, captions: false, folderButton: true).size.height <= 973)
}

@Test func panneauCentreEtBorne() {
    let layout = StripLayout(count: 5, captions: false, folderButton: true)
    let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    #expect(layout.origin(anchor: CGPoint(x: 1000, y: 70), screen: screen).x == 1000 - layout.size.width / 2)
    #expect(layout.origin(anchor: CGPoint(x: 1915, y: 70), screen: screen).x == 1920 - layout.size.width - 8)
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

@Test func apercuACoteDuPanneau() throws {
    let visible = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    let panel = CGRect(x: 1300, y: 70, width: 204, height: 900)
    let big = CGSize(width: 3000, height: 2000)
    let frame = try #require(PreviewPlacement.frame(natural: big, panel: panel, visible: visible))
    #expect(frame.maxX <= panel.minX - PreviewPlacement.gap + 1) // côté le plus large : à gauche
    #expect(frame.minX >= PreviewPlacement.margin - 1)
    let half = try #require(PreviewPlacement.frame(natural: big, panel: panel, visible: visible, fraction: 0.5))
    #expect(abs(half.width - frame.width / 2) <= 2)
    #expect(abs(half.maxX - frame.maxX) <= 1) // toujours collé au panneau
    let small = try #require(PreviewPlacement.frame(natural: CGSize(width: 200, height: 100), panel: panel, visible: visible))
    #expect(small.width == 200) // jamais agrandie
    // Un document (PDF…) n'a pas de taille propre : il remplit la place.
    let document = try #require(PreviewPlacement.frame(natural: CGSize(width: 210, height: 297), panel: panel,
                                                       visible: visible, upscale: true))
    #expect(document.height >= 1080 - PreviewPlacement.margin * 2 - 1)
    // À la hauteur de l'élément survolé, sans sortir de l'écran.
    let low = try #require(PreviewPlacement.frame(natural: CGSize(width: 600, height: 300), panel: panel, visible: visible, alignY: 400))
    #expect(low.midY == 400)
    let bottom = try #require(PreviewPlacement.frame(natural: CGSize(width: 600, height: 300), panel: panel, visible: visible, alignY: 90))
    #expect(bottom.minY == PreviewPlacement.margin)
    let top = try #require(PreviewPlacement.frame(natural: CGSize(width: 600, height: 300), panel: panel, visible: visible, alignY: 1070))
    #expect(top.maxY == 1080 - PreviewPlacement.margin)
    let leftPanel = CGRect(x: 100, y: 70, width: 204, height: 900)
    let right = try #require(PreviewPlacement.frame(natural: big, panel: leftPanel, visible: visible))
    #expect(right.minX >= leftPanel.maxX + PreviewPlacement.gap - 1)
    #expect(PreviewPlacement.frame(natural: big, panel: CGRect(x: 100, y: 0, width: 204, height: 500),
                                   visible: CGRect(x: 0, y: 0, width: 500, height: 600)) == nil)
}

@Test func listeAuDessusDesCartes() {
    let medium = StripLayout.cardSizes[1]
    // 5 cartes, et la place restante en lignes : une quinzaine sur un grand écran.
    let split = StripLayout.split(height: 1050, card: medium, captions: false, wanted: 5, total: 60)
    #expect(split.cards == 5)
    #expect(split.rows == 16)
    #expect(StripLayout.split(height: 1050, card: medium, captions: false, wanted: 5, total: 8).rows == 3)
    #expect(StripLayout.split(height: 1050, card: medium, captions: false, wanted: 5, total: 3) == (3, 0))
    // Petit écran : moins de cartes, et la liste prend ce qui reste.
    #expect(StripLayout.split(height: 300, card: medium, captions: false, wanted: 5, total: 60) == (1, 5))
    #expect(StripLayout.split(height: 180, card: medium, captions: false, wanted: 5, total: 60) == (1, 0))

    let layout = StripLayout(count: split.cards, listCount: 55, rows: split.rows, captions: false, folderButton: true)
    #expect(layout.size.height <= 1050)
    // Avec une liste, le panneau s'élargit pour laisser lire les noms.
    let small = StripLayout(count: 5, listCount: 55, rows: 10, card: StripLayout.cardSizes[0], captions: false, folderButton: true)
    #expect(small.size.width == StripLayout.listMinWidth + StripLayout.padding * 2)
    #expect(small.cardFrame(0).width == small.listFrame.width)
    #expect(layout.listFrame.minY > layout.cardFrame(4).maxY)
    #expect(layout.headerFrame.minY > layout.listFrame.maxY)
    // La ligne du bas est le fichier qui suit les cartes ; plus haut, des fichiers plus anciens.
    let bottom = CGPoint(x: layout.listFrame.midX, y: layout.listFrame.minY + 2)
    let top = CGPoint(x: layout.listFrame.midX, y: layout.listFrame.maxY - 2)
    #expect(layout.hit(at: bottom) == .row(5))
    #expect(layout.hit(at: top) == .row(20))
    // En défilant, on remonte vers les plus anciens, jusqu'au dernier.
    #expect(layout.maxScroll == 39 * StripLayout.rowHeight)
    #expect(layout.hit(at: top, scroll: layout.maxScroll) == .row(59))
    #expect(layout.hit(at: bottom, scroll: StripLayout.rowHeight * 2) == .row(7))
    // Une ligne hors de vue n'a plus de cadre visible.
    #expect(layout.itemFrame(59).isEmpty || layout.itemFrame(59).isNull)
    #expect(layout.itemFrame(5).height == StripLayout.rowHeight)
}
