import AppKit
import SwiftUI

/// La bibliothèque d'icônes proposée pour les dossiers : un symbole blanc sur un carré de couleur,
/// aux proportions des icônes macOS.
enum IconLibrary {
    struct Tint: Identifiable, Equatable {
        let name: String
        let top: UInt32
        let bottom: UInt32
        var id: String { name }
    }

    struct Group: Identifiable {
        let title: String
        let symbols: [String]
        var id: String { title }
    }

    static let tints: [Tint] = [
        Tint(name: "Bleu", top: 0x38BDF8, bottom: 0x4F46E5),
        Tint(name: "Ciel", top: 0x7DD3FC, bottom: 0x0284C7),
        Tint(name: "Turquoise", top: 0x5EEAD4, bottom: 0x0F766E),
        Tint(name: "Vert", top: 0x86EFAC, bottom: 0x15803D),
        Tint(name: "Jaune", top: 0xFDE047, bottom: 0xD97706),
        Tint(name: "Orange", top: 0xFDBA74, bottom: 0xEA580C),
        Tint(name: "Rouge", top: 0xFCA5A5, bottom: 0xDC2626),
        Tint(name: "Rose", top: 0xF9A8D4, bottom: 0xDB2777),
        Tint(name: "Violet", top: 0xC4B5FD, bottom: 0x7C3AED),
        Tint(name: "Marron", top: 0xD6B48C, bottom: 0x8B5A2B),
        Tint(name: "Gris", top: 0xCBD5E1, bottom: 0x475569),
        Tint(name: "Noir", top: 0x52525B, bottom: 0x18181B),
    ]

    /// Les symboles absents de la version de macOS en cours sont écartés.
    static let groups: [Group] = [
        Group(title: "Dossiers et fichiers", symbols: [
            "folder.fill", "arrow.down.circle.fill", "square.and.arrow.down.fill", "tray.full.fill",
            "archivebox.fill", "shippingbox.fill", "doc.fill", "doc.text.fill", "doc.richtext.fill",
            "doc.on.doc.fill", "doc.zipper", "paperclip", "externaldrive.fill", "internaldrive.fill",
            "icloud.fill", "trash.fill", "clock.fill", "bookmark.fill", "tag.fill", "pin.fill",
        ]),
        Group(title: "Images et médias", symbols: [
            "photo.fill", "photo.on.rectangle.angled", "camera.fill", "camera.viewfinder",
            "rectangle.dashed", "video.fill", "film.fill", "play.rectangle.fill", "music.note",
            "headphones", "mic.fill", "waveform", "tv.fill", "paintbrush.fill", "paintpalette.fill",
            "pencil.and.outline", "scribble.variable", "wand.and.stars", "sparkles", "eye.fill",
        ]),
        Group(title: "Travail", symbols: [
            "briefcase.fill", "building.2.fill", "person.fill", "person.2.fill", "envelope.fill",
            "paperplane.fill", "phone.fill", "message.fill", "calendar", "checklist",
            "list.bullet.clipboard.fill", "signature", "chart.bar.fill", "chart.pie.fill",
            "chart.line.uptrend.xyaxis", "tablecells.fill", "rectangle.on.rectangle.angled.fill",
            "printer.fill", "scanner.fill", "megaphone.fill",
        ]),
        Group(title: "Argent et achats", symbols: [
            "eurosign.circle.fill", "banknote.fill", "creditcard.fill", "cart.fill", "bag.fill",
            "gift.fill", "receipt.fill", "percent", "building.columns.fill", "scalemass.fill",
        ]),
        Group(title: "Code et outils", symbols: [
            "chevron.left.forwardslash.chevron.right", "terminal.fill", "curlybraces", "cube.fill",
            "server.rack", "cpu.fill", "network", "globe", "link", "gearshape.fill",
            "wrench.and.screwdriver.fill", "hammer.fill", "ant.fill", "puzzlepiece.fill",
            "bolt.fill", "lock.fill", "key.fill", "desktopcomputer", "laptopcomputer", "iphone",
        ]),
        Group(title: "Études et lecture", symbols: [
            "book.fill", "books.vertical.fill", "book.closed.fill", "newspaper.fill", "magazine.fill",
            "graduationcap.fill", "pencil", "highlighter", "ruler.fill", "function",
            "character.book.closed.fill", "quote.bubble.fill", "lightbulb.fill", "brain.head.profile",
            "atom", "flask.fill",
        ]),
        Group(title: "Vie quotidienne", symbols: [
            "house.fill", "heart.fill", "star.fill", "flag.fill", "bell.fill", "airplane", "car.fill",
            "bicycle", "map.fill", "mappin.and.ellipse", "leaf.fill", "flame.fill", "sun.max.fill",
            "moon.fill", "pawprint.fill", "fork.knife", "cup.and.saucer.fill", "gamecontroller.fill",
            "figure.run", "cross.case.fill", "face.smiling.fill", "theatermasks.fill", "trophy.fill",
            "birthday.cake.fill",
        ]),
    ].map { group in
        Group(title: group.title, symbols: group.symbols.filter {
            NSImage(systemSymbolName: $0, accessibilityDescription: nil) != nil
        })
    }

    private static func color(_ hex: UInt32) -> CGColor {
        CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }

    /// Dessine l'icône : carré arrondi en dégradé, symbole blanc au centre.
    static func image(symbol: String, tint: Tint, size: CGFloat = 1024) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { bounds in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let unit = bounds.width / 1024
            // Mêmes marges et même arrondi que l'icône de l'app.
            let tile = bounds.insetBy(dx: 100 * unit, dy: 100 * unit)
            ctx.saveGState()
            ctx.addPath(CGPath(roundedRect: tile, cornerWidth: 185 * unit, cornerHeight: 185 * unit, transform: nil))
            ctx.clip()
            if let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                         colors: [color(tint.top), color(tint.bottom)] as CFArray,
                                         locations: [0, 1]) {
                ctx.drawLinearGradient(gradient, start: CGPoint(x: tile.midX, y: tile.maxY),
                                       end: CGPoint(x: tile.midX, y: tile.minY), options: [])
            }
            ctx.restoreGState()

            let configuration = NSImage.SymbolConfiguration(pointSize: 400 * unit, weight: .semibold)
            guard let glyph = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration) else { return true }
            // Le symbole tient dans un carré de 500 points, sans être déformé.
            let box = 500 * unit
            let scale = min(1, box / max(glyph.size.width, glyph.size.height))
            let drawn = NSSize(width: glyph.size.width * scale, height: glyph.size.height * scale)
            let rect = NSRect(x: bounds.midX - drawn.width / 2, y: bounds.midY - drawn.height / 2,
                              width: drawn.width, height: drawn.height)
            ctx.setShadow(offset: CGSize(width: 0, height: -8 * unit), blur: 24 * unit,
                          color: CGColor(gray: 0, alpha: 0.22))
            // Le symbole est dessiné d'une seule teinte (ses découpes restent à jour), puis blanchi.
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            glyph.draw(in: rect)
            ctx.setBlendMode(.sourceIn)
            ctx.setFillColor(CGColor(gray: 1, alpha: 1))
            ctx.fill(bounds)
            ctx.endTransparencyLayer()
            return true
        }
    }
}

/// Le choix d'une icône : une couleur, puis un symbole. Un clic sur un symbole l'applique.
struct IconPicker: View {
    let current: NSImage
    let apply: (NSImage) -> Void
    let chooseFile: () -> Void
    let reset: () -> Void

    @AppStorage("icones.couleur") private var tintName = IconLibrary.tints[0].name
    @State private var applied: String?

    private var tint: IconLibrary.Tint {
        IconLibrary.tints.first { $0.name == tintName } ?? IconLibrary.tints[0]
    }

    private let columns = Array(repeating: GridItem(.fixed(44), spacing: 6), count: 8)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 7) {
                ForEach(IconLibrary.tints) { item in
                    Button { tintName = item.name } label: {
                        Circle()
                            .fill(LinearGradient(colors: [Color(hex: item.top), Color(hex: item.bottom)],
                                                 startPoint: .top, endPoint: .bottom))
                            .frame(width: 22, height: 22)
                            .overlay(Circle().strokeBorder(Color.primary, lineWidth: item == tint ? 2 : 0)
                                .padding(-3))
                    }
                    .buttonStyle(.plain)
                    .help(item.name)
                }
            }
            .padding(.horizontal, 3)

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(IconLibrary.groups) { group in
                        Text(group.title).font(.caption).foregroundStyle(.secondary)
                        LazyVGrid(columns: columns, alignment: .leading, spacing: 6) {
                            ForEach(group.symbols, id: \.self) { symbol in
                                Button {
                                    applied = symbol
                                    apply(IconLibrary.image(symbol: symbol, tint: tint))
                                } label: {
                                    Image(nsImage: IconLibrary.image(symbol: symbol, tint: tint, size: 96))
                                        .resizable().frame(width: 44, height: 44)
                                        .overlay(RoundedRectangle(cornerRadius: 10)
                                            .strokeBorder(Color.accentColor, lineWidth: applied == symbol ? 2 : 0))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.trailing, 6)
            }
            .frame(height: 330)

            Divider()
            HStack {
                Button("Choisir une image…") { chooseFile() }
                Button("Icône par défaut") { applied = nil; reset() }
                Spacer()
            }
        }
        .padding(14)
        .frame(width: 8 * 44 + 7 * 6 + 34)
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
