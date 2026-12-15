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
    // Le cadre et le nom s'ajoutent autour de l'image, sans dépasser la place ; largeur minimale tenue.
    let chrome = CGSize(width: 24, height: 50)
    let framed = try #require(PreviewPlacement.frame(natural: CGSize(width: 200, height: 100), panel: panel,
                                                     visible: visible, chrome: chrome, minWidth: 240))
    #expect(framed.size == CGSize(width: 240, height: 150))
    let framedDocument = try #require(PreviewPlacement.frame(natural: CGSize(width: 210, height: 297), panel: panel,
                                                             visible: visible, upscale: true, chrome: chrome))
    #expect(framedDocument.height <= 1080 - PreviewPlacement.margin * 2)
    #expect(framedDocument.height >= 1080 - PreviewPlacement.margin * 2 - 1)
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

@Test func boutonsDuNouveauFichier() {
    let layout = StripLayout(count: 1, width: 240, captions: false, folderButton: false, instantButtons: true)
    let copy = layout.copyButtonFrame, expand = layout.expandButtonFrame
    #expect(layout.hit(at: CGPoint(x: copy.midX, y: copy.midY)) == .copyButton)
    #expect(layout.hit(at: CGPoint(x: expand.minX + 10, y: expand.midY)) == .expandButton)
    #expect(layout.hit(at: CGPoint(x: expand.maxX - 2, y: expand.midY)) == .expandButton)
    #expect(copy.maxX == layout.headerFrame.maxX) // tout à droite
    #expect(expand.maxX <= copy.minX)
    #expect(layout.hit(at: CGPoint(x: layout.cardFrame(0).midX, y: layout.cardFrame(0).midY)) == .card(0))
    // Dans la liste, ces boutons n'existent pas.
    let list = StripLayout(count: 1, captions: false, folderButton: true, instantButtons: true)
    #expect(list.hit(at: CGPoint(x: list.folderButtonFrame.midX, y: list.folderButtonFrame.midY)) == .folderButton)
}

@Test func repartitionCartesEtListe() {
    let medium = StripLayout.cardSizes[1]
    // Tout tient : pas de défilement.
    let few = StripLayout.split(height: 1050, card: medium, captions: false, wanted: 3, total: 5)
    #expect(few.cards == 3)
    #expect(StripLayout(count: 3, listCount: 2, viewHeight: few.viewHeight, captions: false, folderButton: true).maxScroll == 0)
    #expect(StripLayout.split(height: 1050, card: medium, captions: false, wanted: 3, total: 2).cards == 2)
    #expect(StripLayout.split(height: 1050, card: medium, captions: false, wanted: 99, total: 60).cards == StripLayout.maxFiles)
    // Trop de fichiers : le panneau tient dans la hauteur, sur une ligne entière, et le reste défile.
    let many = StripLayout.split(height: 1050, card: medium, captions: false, wanted: 3, total: 60)
    let layout = StripLayout(count: many.cards, listCount: 57, viewHeight: many.viewHeight, captions: false, folderButton: true)
    #expect(layout.size.height <= 1050)
    #expect(layout.size.height > 1050 - StripLayout.rowHeight)
    #expect(layout.maxScroll == layout.contentHeight - layout.viewHeight)
    #expect(layout.maxScroll > 0)
    // Même les cartes seules défilent si l'écran est trop petit.
    let tight = StripLayout.split(height: 300, card: medium, captions: false, wanted: 5, total: 5)
    #expect(tight.cards == 5)
    #expect(StripLayout(count: 5, viewHeight: tight.viewHeight, captions: false, folderButton: true).size.height == 300)
}

@Test func toutDefileEnsemble() {
    let layout = StripLayout(count: 3, listCount: 57, viewHeight: 700, captions: false, folderButton: true)
    let view = layout.viewFrame
    #expect(layout.rowFrame(3).minY > layout.cardFrame(2).maxY)
    #expect(layout.headerFrame.minY > view.maxY)
    // Avec une liste, le panneau s'élargit pour laisser lire les noms.
    let small = StripLayout(count: 3, listCount: 5, card: StripLayout.cardSizes[0], captions: false, folderButton: true)
    #expect(small.size.width == StripLayout.listMinWidth + StripLayout.padding * 2)
    #expect(small.cardFrame(0).width == small.rowFrame(3).width)
    // La largeur des réglages l'emporte, bornée.
    let wide = StripLayout(count: 3, listCount: 5, width: 400, captions: false, folderButton: true)
    #expect(wide.size.width == 400 + StripLayout.padding * 2)
    #expect(wide.cardFrame(0).width == 400)
    #expect(StripLayout(count: 1, width: 9999, captions: false, folderButton: true).contentWidth == StripLayout.widths.upperBound)

    let bottom = CGPoint(x: view.midX, y: view.minY + 5)
    let top = CGPoint(x: view.midX, y: view.maxY - 2)
    #expect(layout.hit(at: bottom) == .card(0))
    #expect(layout.hit(at: CGPoint(x: view.midX, y: layout.rowFrame(3).midY)) == .row(3))
    // En défilant, tout descend : la carte la plus récente sort par le bas, puis toutes les cartes.
    let oneCard = layout.cardFrame(1).minY - layout.cardFrame(0).minY
    #expect(layout.hit(at: bottom, scroll: oneCard) == .card(1))
    #expect(layout.itemFrame(0, scroll: oneCard).isEmpty || layout.itemFrame(0, scroll: oneCard).isNull)
    let pastCards = layout.listBottom() - view.minY
    #expect(layout.hit(at: bottom, scroll: pastCards) == .row(3))
    #expect(layout.hit(at: bottom, scroll: pastCards + StripLayout.rowHeight * 2) == .row(5))
    // Tout en haut de la liste : le fichier le plus ancien.
    #expect(layout.hit(at: top, scroll: layout.maxScroll) == .row(59))
    #expect(layout.itemFrame(59).isEmpty || layout.itemFrame(59).isNull)
    #expect(layout.itemFrame(59, scroll: layout.maxScroll).height == StripLayout.rowHeight)
    // Hors de la zone qui défile, rien n'est cliquable.
    #expect(layout.hit(at: CGPoint(x: view.midX, y: view.maxY + 3), scroll: 50) == nil)
}

@Test func rechercheDatesEtVersions() {
    #expect(FileLister.matches("Capture d'écran 2026.png", query: "ecran 2026"))
    #expect(FileLister.matches("Facture Été.PDF", query: "ete pdf"))
    #expect(!FileLister.matches("Facture.pdf", query: "devis"))
    #expect(FileLister.matches("n'importe", query: ""))

    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }
    let now = date(2026, 12, 15, 10, 30)
    #expect(DateLabel.text(for: date(2026, 12, 15, 10, 23), now: now, calendar: calendar) == "Aujourd'hui 10:23")
    #expect(DateLabel.text(for: date(2026, 12, 14, 21, 26), now: now, calendar: calendar) == "Hier 21:26")
    #expect(DateLabel.text(for: date(2026, 12, 9, 8, 5), now: now, calendar: calendar) == "9 déc. 08:05")
    #expect(DateLabel.text(for: date(2025, 3, 2, 8, 5), now: now, calendar: calendar) == "2 mars 2025 08:05")

    #expect(Version.isNewer("v0.2", than: "0.1"))
    #expect(Version.isNewer("1.10", than: "1.9.4"))
    #expect(!Version.isNewer("0.1", than: "0.1.0"))
    #expect(!Version.isNewer("v0.1", than: "0.2"))
}

@Test func epinglesEtDefilementAuClavier() {
    let layout = StripLayout(count: 3, listCount: 57, viewHeight: 700, captions: false, folderButton: true)
    let pin = layout.pinFrame(4), cardPin = layout.pinFrame(0)
    #expect(layout.hit(at: CGPoint(x: pin.midX, y: pin.midY)) == .pin(4))
    #expect(layout.hit(at: CGPoint(x: cardPin.midX, y: cardPin.midY)) == .pin(0))
    #expect(layout.hit(at: CGPoint(x: layout.rowFrame(4).minX + 30, y: pin.midY)) == .row(4))
    // Pas d'épingle sur le nouveau fichier affiché seul.
    let instant = StripLayout(count: 1, width: 240, captions: false, folderButton: false, instantButtons: true)
    #expect(instant.hit(at: CGPoint(x: instant.pinFrame(0).midX, y: instant.pinFrame(0).midY)) == .card(0))
    #expect(instant.hit(at: CGPoint(x: instant.trashButtonFrame.midX, y: instant.trashButtonFrame.midY)) == .trashButton)
    #expect(instant.expandButtonFrame.maxX <= instant.trashButtonFrame.minX)
    // Aller à un fichier hors de vue le fait entrer tout juste dans la zone ; un fichier visible ne bouge rien.
    #expect(layout.scrollRevealing(1, scroll: 0) == 0)
    let far = layout.scrollRevealing(59, scroll: 0)
    #expect(far == layout.maxScroll)
    #expect(layout.itemFrame(59, scroll: far).height == StripLayout.rowHeight)
    let back = layout.scrollRevealing(0, scroll: far)
    #expect(back == 0)
    let middle = layout.scrollRevealing(40, scroll: 0)
    #expect(layout.itemFrame(40, scroll: middle).height == StripLayout.rowHeight)
    #expect(layout.rowFrame(40, scroll: middle).maxY == layout.viewFrame.maxY)
}
