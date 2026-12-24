import SwiftUI
import UIKit

// Le pagine dell'agenda: carta, righe, impegni, appunti, rubrica, album.

enum Carta {
    static let nomi = ["Avorio", "Vergata", "Cotone"]
    private static let file = ["carta-avorio", "carta-vergata", "carta-cotone"]
    private static let righe: [UInt32] = [0xCBD3E4, 0xD3C3A0, 0xD3D5DA]
    private static let margini: [UInt32] = [0xE9ABA6, 0xC98F86, 0xDCB0AB]
    private static let tagli: [(UInt32, UInt32)] = [(0xE8D9AE, 0xC9A64F), (0xEFE5CD, 0xD2C19A), (0xF4EFE2, 0xCFC8B6)]

    @MainActor static func trama(_ c: Int) -> UIImage { Immagini.prendi(file[c], scala: 2) }
    static func riga(_ c: Int) -> Color { Color(hex: righe[c]) }
    static func margine(_ c: Int) -> Color { Color(hex: margini[c]) }
    static func taglio(_ c: Int) -> (Color, Color) { (Color(hex: tagli[c].0), Color(hex: tagli[c].1)) }
}

enum Testo {
    static func stretto(_ s: CGFloat) -> Font { .custom("BarlowCondensed-SemiBold", fixedSize: s) }
    static func corsivo(_ s: CGFloat) -> Font { .custom("BarlowCondensed-ExtraBoldItalic", fixedSize: s) }
    static func normale(_ s: CGFloat) -> Font { .custom("Barlow-Regular", fixedSize: s) }
    static func medio(_ s: CGFloat) -> Font { .custom("Barlow-Medium", fixedSize: s) }
    static func forte(_ s: CGFloat) -> Font { .custom("Barlow-SemiBold", fixedSize: s) }
}

extension Color {
    static let navy = Color(hex: 0x14235A), blu = Color(hex: 0x1D3FA5), rosso = Color(hex: 0xE2231A), foglio = Color(hex: 0xF7F4EA)
    static let rigo = Color(hex: 0xD5DAE6), inchiostro = Color(hex: 0x1B2233), panna = Color(hex: 0xFFFDF7), grigio = Color(hex: 0x5A6278)
}

extension Tema {
    static let agenda = Tema(tinta: .blu, inchiostro: .inchiostro, fondo: .panna, rigo: .rigo, grigio: .grigio, allarme: .rosso, onda: .rosso, avviso: .navy,
                             annulla: Color(hex: 0xF4C930), raggioTasto: 12, fascia: nil, titolo: Testo.corsivo(28), titoloMaiuscolo: true,
                             testo: Testo.normale, medio: Testo.medio, forte: Testo.forte)
}

/// Il foglio: carta vera, filigrana nella vergata, piega verso il dorso, angoli tondi a destra.
struct Foglio<C: View>: View {
    let carta: Int
    @ViewBuilder let dentro: () -> C

    var body: some View {
        ZStack(alignment: .topLeading) {
            Image(uiImage: Carta.trama(carta)).resizable(resizingMode: .tile)
            if carta == 1 {
                GeometryReader { g in
                    let w = min(g.size.width * 0.72, 340)
                    Image(uiImage: Immagini.prendi("filigrana")).resizable().frame(width: w, height: w * 219 / 536)
                        .rotationEffect(.degrees(-11))
                        .opacity(0.62)
                        .position(x: g.size.width / 2 + w * 0.04, y: g.size.height / 2)
                }
                .allowsHitTesting(false)
            }
            dentro()
            HStack(spacing: 0) {
                LinearGradient(stops: [.init(color: Color(hex: 0x463214, 0.3), location: 0), .init(color: Color(hex: 0x463214, 0.1), location: 9 / 44),
                                       .init(color: Color(hex: 0x463214, 0.03), location: 24 / 44), .init(color: Color(hex: 0x463214, 0), location: 1)],
                               startPoint: .leading, endPoint: .trailing).frame(width: 44)
                Spacer(minLength: 0)
            }
            .allowsHitTesting(false)
        }
        .foregroundStyle(Color.inchiostro)
        .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: 13, topTrailingRadius: 13))
    }
}

/// Il bordo delle pagine sotto, che spunta a destra.
struct Taglio: View {
    let carta: Int

    var body: some View {
        let c = Carta.taglio(carta)
        Canvas { x, m in
            x.fill(Path(CGRect(origin: .zero, size: m)), with: .color(c.0))
            var p = Path()
            for i in stride(from: 1.5, to: m.width, by: 2) { p.move(to: CGPoint(x: i, y: 0)); p.addLine(to: CGPoint(x: i, y: m.height)) }
            x.stroke(p, with: .color(c.1), lineWidth: 1)
        }
        .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: 14, topTrailingRadius: 14))
        .shadow(color: Color(hex: 0x1E180A, 0.3), radius: 6, y: 5)
        .padding(EdgeInsets(top: 2, leading: 0, bottom: -1, trailing: -5))
    }
}

struct Verticale: View {
    let carta: Int
    var body: some View {
        Rectangle().fill(Carta.margine(carta)).frame(width: 1).padding(.leading, 46).frame(maxHeight: .infinity).allowsHitTesting(false)
    }
}

// MARK: - Il giorno

struct PaginaGiorno: View {
    let modello: Modello
    let giorno: String

    var body: some View {
        let carta = modello.dati.scelte.carta
        let tutti = modello.impegni(giorno)
        Foglio(carta: carta) {
            Verticale(carta: carta)
            VStack(spacing: 0) {
                ForEach(7..<21, id: \.self) { h in
                    riga(h, tutti.filter { i in
                        let o = i.minuti / 60
                        return o == h || (h == 7 && o < 7) || (h == 20 && o > 20)
                    }, carta)
                }
            }
        }
    }

    private func riga(_ h: Int, _ lista: [Impegno], _ carta: Int) -> some View {
        HStack(spacing: 10) {
            Text("\(h)").font(Testo.stretto(17)).monospacedDigit().foregroundStyle(Color(hex: 0x8F96AB)).frame(width: 46)
            Affiancati(spazio: 6) {
                ForEach(lista) { i in
                    Button { modello.libroGiorni.seFermo { modello.scheda = .impegno(i, nuovo: false) } } label: { etichetta(i) }
                        .buttonStyle(Premi(scala: 0.96))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.trailing, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            modello.libroGiorni.seFermo { modello.scheda = .impegno(Impegno(giorno: giorno, ora: String(format: "%02d:00", h), titolo: "", avviso: modello.dati.scelte.avviso), nuovo: true) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Ore \(h)")
        .overlay(alignment: .bottom) { if h < 20 { Carta.riga(carta).frame(height: 1).allowsHitTesting(false) } }
    }

    private func etichetta(_ i: Impegno) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(i.ora).font(Testo.stretto(15)).monospacedDigit().foregroundStyle(Color.rosso).fixedSize()
            Text(i.titolo).font(Testo.medio(14.5)).lineLimit(1)
        }
        .padding(.vertical, 3)
        .padding(.leading, 12)
        .padding(.trailing, 9)
        .background(alignment: .leading) {
            ZStack(alignment: .leading) {
                UnevenRoundedRectangle(bottomTrailingRadius: 7, topTrailingRadius: 7).fill(.white.opacity(0.55))
                Color.rosso.frame(width: 3)
            }
        }
    }
}

/// Gli impegni della stessa ora, uno accanto all'altro: ognuno prende il suo spazio e, se non basta, si accorcia solo il più lungo.
struct Affiancati: Layout {
    var spazio: CGFloat

    private func larghe(_ s: Subviews, _ totale: CGFloat) -> [CGFloat] {
        let ideali = s.map { $0.sizeThatFits(.unspecified).width.rounded(.up) }
        var resto = max(0, totale - spazio * CGFloat(max(0, s.count - 1)))
        if ideali.reduce(0, +) <= resto { return ideali }
        var esito = ideali
        for (n, i) in ideali.indices.sorted(by: { ideali[$0] < ideali[$1] }).enumerated() {
            esito[i] = min(ideali[i], resto / CGFloat(ideali.count - n))
            resto -= esito[i]
        }
        return esito
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let l = larghe(subviews, proposal.width ?? .infinity)
        return CGSize(width: l.reduce(0, +) + spazio * CGFloat(max(0, l.count - 1)), height: subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0)
    }

    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = b.minX
        for (v, l) in zip(subviews, larghe(subviews, b.width)) {
            v.place(at: CGPoint(x: x, y: b.midY), anchor: .leading, proposal: ProposedViewSize(width: l, height: nil))
            x += l + spazio
        }
    }
}

// MARK: - Appunti

/// Divide il testo in righe e in pagine, con le righe a 31 punti come quelle stampate.
@MainActor
enum Impagina {
    static let passo: CGFloat = 31, inizio: CGFloat = 58
    private static var memoria: [Int: [[String]]] = [:]

    static func righe(per alta: CGFloat) -> Int { max(4, Int((alta - inizio - 34) / passo)) }

    /// Pagine → righe. La prima pagina lascia il posto alla foto attaccata in alto a destra.
    static func pagine(_ testo: String, largo: CGFloat, alta: CGFloat, foto: Bool) -> [[String]] {
        let n = righe(per: alta)
        guard !testo.isEmpty, largo > 60 else { return [[]] }
        var h = Hasher()
        h.combine(testo); h.combine(Int(largo)); h.combine(n); h.combine(foto)
        let k = h.finalize()
        if let p = memoria[k] { return p }
        let stile = NSMutableParagraphStyle()
        stile.minimumLineHeight = passo
        stile.maximumLineHeight = passo
        stile.lineBreakMode = .byWordWrapping
        let deposito = NSTextStorage(string: testo, attributes: [.font: UIFont(name: "Barlow-Medium", size: 16.5) ?? .systemFont(ofSize: 16.5), .paragraphStyle: stile])
        let regia = NSLayoutManager(), gabbia = NSTextContainer(size: CGSize(width: largo, height: .greatestFiniteMagnitude))
        gabbia.lineFragmentPadding = 0
        if foto { gabbia.exclusionPaths = [UIBezierPath(rect: CGRect(x: largo - 122, y: 0, width: 122, height: 4 * passo - 2))] }
        regia.addTextContainer(gabbia)
        deposito.addLayoutManager(regia)
        regia.ensureLayout(for: gabbia)
        var tutte: [String] = []
        let ns = testo as NSString
        regia.enumerateLineFragments(forGlyphRange: regia.glyphRange(for: gabbia)) { _, _, _, g, _ in
            let c = regia.characterRange(forGlyphRange: g, actualGlyphRange: nil)
            tutte.append(ns.substring(with: c).trimmingCharacters(in: .newlines))
        }
        var p: [[String]] = []
        while !tutte.isEmpty { p.append(Array(tutte.prefix(n))); tutte.removeFirst(min(n, tutte.count)) }
        if p.isEmpty { p = [[]] }
        if memoria.count > 60 { memoria.removeAll() }
        memoria[k] = p
        return p
    }
}

/// La carta degli appunti: righe stampate, oppure puntini nella cotone.
struct Rigatura: View {
    let carta: Int

    var body: some View {
        let c = Carta.riga(carta)
        Canvas { x, m in
            var p = Path()
            if carta == 2 {
                for y in stride(from: 58 + 7.75, to: m.height, by: 15.5) {
                    for i in stride(from: 7.75, to: m.width, by: 15.5) where i > 47 { p.addEllipse(in: CGRect(x: i - 1.1, y: y - 1.1, width: 2.2, height: 2.2)) }
                }
                x.fill(p, with: .color(Color(hex: 0xB3B8C4)))
            } else {
                for y in stride(from: 58 + 30.5, to: m.height, by: 31) { p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: m.width, y: y)) }
                x.stroke(p, with: .color(c), lineWidth: 1)
            }
        }
        .allowsHitTesting(false)
    }
}

struct PaginaIndice: View {
    let modello: Modello
    let pagina: Int
    let perPagina: Int
    let apri: (Appunto) -> Void

    var body: some View {
        let carta = modello.dati.scelte.carta, tutti = modello.dati.appunti
        Foglio(carta: carta) {
            Verticale(carta: carta)
            VStack(spacing: 0) {
                ForEach(Array(tutti.enumerated().dropFirst(pagina * perPagina).prefix(perPagina)), id: \.element.id) { i, a in
                    Button { modello.libroAppunti.seFermo { apri(a) } } label: {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(a.titolo.isEmpty ? "Senza titolo" : a.titolo).font(Testo.stretto(20)).lineLimit(1)
                                Text(sotto(a)).font(Testo.normale(12.5)).foregroundStyle(Color(hex: 0x6A7186)).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            if let f = a.foto, let s = modello.dati.foto.first(where: { $0.id == f }), let im = Fototeca.mini(s.file, lato: 60) {
                                Image(uiImage: im).resizable().scaledToFill().frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 5))
                                    .shadow(color: .black.opacity(0.3), radius: 1.5, y: 1).rotationEffect(.degrees(2))
                            }
                        }
                        .padding(.leading, 60)
                        .padding(.trailing, 16)
                        .frame(height: 57)
                        .overlay(alignment: .leading) { Text("\(i + 1)").font(Testo.corsivo(17)).foregroundStyle(Color.rosso).frame(width: 46) }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(Premi(scala: 0.98))
                    .overlay(alignment: .bottom) { Carta.riga(carta).frame(height: 1).offset(y: 1) }
                    .padding(.bottom, 1)
                }
            }
            .padding(.top, 14)
        }
    }

    private func sotto(_ a: Appunto) -> String {
        if !a.testo.isEmpty { return a.testo.split(whereSeparator: \.isNewline).first.map(String.init) ?? a.testo }
        return a.inchiostro.isEmpty ? "Vuoto" : "A mano"
    }
}

struct PaginaAppunto: View {
    let modello: Modello
    let indice: Int
    let foglio: Int
    let misura: CGSize
    let viva: Bool
    let scala: CGFloat

    var body: some View {
        let carta = modello.dati.scelte.carta
        if modello.dati.appunti.indices.contains(indice) {
            let a = modello.dati.appunti[indice]
            let foto = a.foto.flatMap { f in modello.dati.foto.first { $0.id == f } }
            let righe = Impagina.pagine(a.testo, largo: misura.width - 74, alta: misura.height, foto: foto != nil)
            Foglio(carta: carta) {
                Rigatura(carta: carta)
                Verticale(carta: carta)
                Text("\(indice + 1)").font(Testo.corsivo(17)).foregroundStyle(Color.rosso).frame(width: 46).padding(.top, 18)
                HStack(alignment: .top) {
                    Text(a.titolo.isEmpty ? "Titolo" : a.titolo).font(Testo.corsivo(25)).lineLimit(1).minimumScaleFactor(0.6)
                        .foregroundStyle(Color.blu.opacity(a.titolo.isEmpty ? 0.32 : 1)).frame(height: 32)
                    Spacer(minLength: 8)
                    Text(Giorno.breve(a.giorno)).font(Testo.normale(12)).foregroundStyle(Color(hex: 0x7D8398)).padding(.top, 9).fixedSize()
                }
                .padding(EdgeInsets(top: 12, leading: 58, bottom: 0, trailing: 16))
                if righe.indices.contains(foglio) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(righe[foglio].enumerated()), id: \.offset) { _, r in
                            Text(r.isEmpty ? " " : r).font(Testo.medio(16.5)).lineLimit(1).fixedSize().frame(height: Impagina.passo)
                        }
                    }
                    .padding(EdgeInsets(top: Impagina.inizio, leading: 58, bottom: 0, trailing: 0))
                }
                if foglio == 0, let f = foto, let im = Fototeca.mini(f.file, lato: 140) {
                    FotoAttaccata(immagine: im).padding(.top, 68).padding(.trailing, 18).frame(maxWidth: .infinity, alignment: .trailing).allowsHitTesting(false)
                }
                if !(viva && modello.penna.chiave == Modello.chiave(a, foglio)),
                   let i = Inchiostro.immagine(a.inchiostro[foglio], largo: a.largo, misura: misura, scala: scala) {
                    Image(uiImage: i).allowsHitTesting(false)
                }
            }
        } else {
            Foglio(carta: carta) { Color.clear }
        }
    }
}

/// Una foto fermata con lo scotch.
struct FotoAttaccata: View {
    let immagine: UIImage

    var body: some View {
        Image(uiImage: immagine).resizable().scaledToFill().frame(width: 104, height: 104).clipped()
            .padding(5).background(.white)
            .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
            .overlay(alignment: .topLeading) {
                Rectangle().fill(Color(hex: 0xEED68C, 0.78)).frame(width: 50, height: 19).rotationEffect(.degrees(-3)).offset(x: 31, y: -12)
            }
            .rotationEffect(.degrees(2.5))
    }
}

// MARK: - Rubrica

struct PaginaRubrica: View {
    let modello: Modello
    let chiave: String
    let perPagina: Int

    var body: some View {
        let carta = modello.dati.scelte.carta
        Foglio(carta: carta) {
            VStack(alignment: .leading, spacing: 0) {
                Text(titolo).font(Testo.corsivo(34)).tracking(0.7).foregroundStyle(Color.rosso).frame(height: 44).padding(.bottom, 4)
                ForEach(lista) { p in
                    Button { modello.libroRubrica.seFermo { modello.scheda = .persona(p) } } label: {
                        HStack(spacing: 12) {
                            Text(p.nome.prefix(1).uppercased()).font(Testo.stretto(16)).foregroundStyle(Color.blu).frame(width: 36, height: 36)
                                .overlay(Circle().strokeBorder(Color.blu, lineWidth: 1.5))
                            VStack(alignment: .leading, spacing: 0) {
                                Text(p.nome).font(Testo.forte(15.5)).lineLimit(1)
                                if !p.ruolo.isEmpty { Text(p.ruolo).font(Testo.normale(12.5)).foregroundStyle(Color.grigio).lineLimit(1) }
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(height: 55)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(Premi(scala: 0.98))
                    .padding(.bottom, 1)
                    .overlay(alignment: .bottom) { Carta.riga(carta).frame(height: 1) }
                }
            }
            .padding(EdgeInsets(top: 12, leading: 22, bottom: 0, trailing: 14))
        }
    }

    private var ricerca: String? { chiave.hasPrefix("?") ? String(chiave.dropFirst()) : nil }

    private var trovati: [Persona] {
        guard let q = ricerca?.piana else { return [] }
        return modello.dati.rubrica.filter { ($0.nome + " " + $0.ruolo).piana.contains(q) }.sorted { $0.nome.localizedStandardCompare($1.nome) == .orderedAscending }
    }

    private var lista: [Persona] {
        if ricerca != nil { return Array(trovati.prefix(perPagina)) }
        let p = chiave.split(separator: ".").compactMap { Int($0) }
        guard p.count == 2 else { return [] }
        return Array(modello.persone(p[0]).dropFirst(p[1] * perPagina).prefix(perPagina))
    }

    private var titolo: String {
        if ricerca != nil { let n = trovati.count; return n == 1 ? "1 trovato" : "\(n) trovati" }
        let g = Int(chiave.split(separator: ".").first ?? "0") ?? 0
        return Modello.lettere[g].map(String.init).joined(separator: " ")
    }
}

// MARK: - Album

struct PaginaAlbum: View {
    let modello: Modello
    let pagina: Int
    let perPagina: Int
    let misura: CGSize

    var body: some View {
        let carta = modello.dati.scelte.carta
        let foto = Array(modello.dati.foto.dropFirst(pagina * perPagina).prefix(perPagina))
        let righe = CGFloat(max(1, perPagina / 2)), w = (misura.width - 56) / 2, h = (misura.height - 28 - 12 * (righe - 1)) / righe
        Foglio(carta: carta) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(0..<Int(righe), id: \.self) { r in
                    HStack(alignment: .top, spacing: 16) {
                        ForEach(0..<2, id: \.self) { c in
                            let i = r * 2 + c
                            if foto.indices.contains(i) { tessera(foto[i], w, h, pari: i % 2 == 1) } else { Color.clear.frame(width: w, height: h) }
                        }
                    }
                }
            }
            .padding(EdgeInsets(top: 14, leading: 24, bottom: 14, trailing: 16))
        }
    }

    private func tessera(_ f: FotoSalvata, _ w: CGFloat, _ h: CGFloat, pari: Bool) -> some View {
        Button { modello.libroFoto.seFermo { modello.mostrata = f } } label: {
            VStack(alignment: .leading, spacing: 0) {
                Group {
                    if let im = Fototeca.mini(f.file, lato: 260) { Image(uiImage: im).resizable().scaledToFill() } else { Color(hex: 0xD8D2C6) }
                }
                .frame(width: w - 10, height: max(20, h - 58)).clipped()
                .padding(5).background(.white)
                .shadow(color: .black.opacity(0.35), radius: 4, y: 3)
                .rotationEffect(.degrees(pari ? 0.9 : -1.2))
                HStack(spacing: 6) {
                    Icona(f.modo.segno, 19, 1.6).foregroundStyle(Color.blu)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(f.nome).font(Testo.stretto(15)).lineLimit(2).lineSpacing(-1).multilineTextAlignment(.leading)
                        Text(Giorno.breve(f.giorno)).font(Testo.normale(11.5)).foregroundStyle(Color(hex: 0x8F96AB))
                    }
                }
                .padding(.top, 8)
                Spacer(minLength: 0)
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(Premi())
    }
}
