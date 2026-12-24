import PencilKit
import PhotosUI
import SwiftUI

// Il libro delle ricette: copertina rigida in maiolica, indice, ricette, pagina per aggiungerne.

enum Lettera {
    /// Il Bodoni ha righe molto alte: nei titoli si usa la versione con l'interlinea stretta, uguale nel disegno.
    static func titolo(_ s: CGFloat) -> Font { .custom("BodoniModaFitto-Bold", fixedSize: s) }
    static func cifra(_ s: CGFloat) -> Font { .custom("BodoniModa-Bold", fixedSize: s) }
    static func dolce(_ s: CGFloat) -> Font { .custom("BodoniModa-Medium", fixedSize: s) }
    static func corsivo(_ s: CGFloat) -> Font { .custom("BodoniModa-MediumItalic", fixedSize: s) }
    static func normale(_ s: CGFloat) -> Font { .custom("Figtree-Regular", fixedSize: s) }
    static func medio(_ s: CGFloat) -> Font { .custom("Figtree-Medium", fixedSize: s) }
    static func forte(_ s: CGFloat) -> Font { .custom("Figtree-SemiBold", fixedSize: s) }
}

extension Color {
    static let ceramica = Color(hex: 0xFCFBF6), cobalto = Color(hex: 0x1E4CA1), limone = Color(hex: 0xF4C930), ocra = Color(hex: 0xC9950A)
    static let foglia = Color(hex: 0x4F8A4B), corallo = Color(hex: 0xCF3B2E), notte = Color(hex: 0x1B2540), velo = Color(hex: 0xD9DFF0), nebbia = Color(hex: 0x6B7390)
}

extension Tema {
    static let cucina = Tema(tinta: .cobalto, inchiostro: .notte, fondo: .ceramica, rigo: Color(hex: 0xC9D1E8), grigio: .nebbia, allarme: .corallo, onda: .ocra, avviso: .notte,
                             annulla: .limone, raggioTasto: 99, fascia: .limone, titolo: Lettera.titolo(30), titoloMaiuscolo: false,
                             testo: Lettera.normale, medio: Lettera.medio, forte: Lettera.forte)
}

/// Il foglio del ricettario, con la copertina che spunta intorno.
struct FoglioRicette<C: View>: View {
    @ViewBuilder let dentro: () -> C

    var body: some View {
        ZStack(alignment: .topLeading) {
            // i fogli sotto
            Canvas { x, m in
                x.fill(Path(CGRect(origin: .zero, size: m)), with: .color(Color(hex: 0xF7EFD8)))
                var p = Path()
                for i in stride(from: 1.5, to: m.width, by: 2) { p.move(to: CGPoint(x: i, y: 0)); p.addLine(to: CGPoint(x: i, y: m.height)) }
                x.stroke(p, with: .color(Color(hex: 0xCDBB90)), lineWidth: 1)
            }
            .frame(width: 8).frame(maxWidth: .infinity, alignment: .trailing)
            .padding(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 1.5))
            ZStack(alignment: .topLeading) {
                Image(uiImage: Immagini.prendi("carta-ricette", scala: 2)).resizable(resizingMode: .tile)
                dentro()
                HStack(spacing: 0) {
                    LinearGradient(stops: [.init(color: Color(hex: 0x463214, 0.3), location: 0), .init(color: Color(hex: 0x463214, 0.1), location: 9 / 44),
                                           .init(color: Color(hex: 0x463214, 0.03), location: 24 / 44), .init(color: Color(hex: 0x463214, 0), location: 1)],
                                   startPoint: .leading, endPoint: .trailing).frame(width: 44)
                    Spacer(minLength: 0)
                }
                .allowsHitTesting(false)
            }
            .foregroundStyle(Color(hex: 0x2B2A33))
            .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: 9, topTrailingRadius: 9))
            .padding(EdgeInsets(top: 5, leading: 0, bottom: 5, trailing: 5))
        }
    }
}

struct Ornamento: View {
    var body: some View {
        Canvas { x, m in
            let s = GraphicsContext.Shading.color(.ocra), c = m.width / 2, y = m.height / 2
            var p = Path()
            p.move(to: CGPoint(x: 2, y: y)); p.addLine(to: CGPoint(x: c - 26, y: y))
            p.move(to: CGPoint(x: c + 26, y: y)); p.addLine(to: CGPoint(x: m.width - 2, y: y))
            p.addPath(TracciatoSVG.leggi("M0 -5.5c4 3 4 8 0 11c-4-3-4-8 0-11zM-18 0c4-4 9-4 13 0c-4 4-9 4-13 0zM5 0c4-4 9-4 13 0c-4 4-9 4-13 0z"), transform: CGAffineTransform(translationX: c, y: y))
            x.stroke(p, with: s, lineWidth: 1)
        }
        .frame(height: 13)
        .padding(.top, 7).padding(.bottom, 8)
    }
}

/// La copertina disegnata, nella proporzione più vicina a questo schermo.
struct CopertinaRicette: View {
    let misura: CGSize

    var body: some View {
        let p = misura.height / max(1, misura.width)
        let h = stride(from: 400, through: 720, by: 40).min { abs(CGFloat($0) / 362 - p) < abs(CGFloat($1) / 362 - p) } ?? 560
        Image(uiImage: Immagini.prendi("copertina-\(h)", "jpg")).resizable()
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 4, bottomTrailingRadius: 11, topTrailingRadius: 11))
            .accessibilityLabel("Libro delle ricette")
    }
}

struct RetroCopertina: View {
    var body: some View {
        Canvas { x, m in
            x.fill(Path(CGRect(origin: .zero, size: m)), with: .color(Color(hex: 0x234F9F)))
            var a = Path(), b = Path()
            for y in stride(from: 0.0, through: m.height + 22, by: 22) {
                for i in stride(from: 0.0, through: m.width + 22, by: 22) {
                    b.addEllipse(in: CGRect(x: i - 5, y: y - 5, width: 10, height: 10))
                    a.addEllipse(in: CGRect(x: i + 11 - 1.8, y: y + 11 - 1.8, width: 3.6, height: 3.6))
                }
            }
            x.fill(b, with: .color(.white.opacity(0.3)))
            x.fill(a, with: .color(.limone))
            for y in [0, m.height - 5] { x.fill(Path(CGRect(x: 0, y: y, width: m.width, height: 5)), with: .color(Color(hex: 0x173C84))) }
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 11, bottomLeadingRadius: 11))
    }
}

/// Misura le pagine: la preparazione si divide su più fogli se non ci sta.
@MainActor
enum Tipografia {
    private static var memoria: [Int: [Range<Int>]] = [:]
    static let corpo: CGFloat = 16, interlinea: CGFloat = 23.4

    static func passi(_ r: Ricetta, _ m: CGSize) -> [Range<Int>] {
        guard m.width > 100 else { return [0..<r.passi.count] }
        var h = Hasher()
        h.combine(r.passi); h.combine(Int(m.width)); h.combine(Int(m.height))
        let k = h.finalize()
        if let p = memoria[k] { return p }
        let largo = m.width - 5 - 50 - 31, alto = m.height - 10 - 14 - 38 - 54
        let font = UIFont(name: "Figtree-Regular", size: corpo) ?? .systemFont(ofSize: corpo)
        var fogli: [Range<Int>] = [], da = 0, y: CGFloat = 0
        for (i, t) in r.passi.enumerated() {
            let b = (t as NSString).boundingRect(with: CGSize(width: largo, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil)
            let a = (b.height / font.lineHeight).rounded(.up) * interlinea + 11
            if y + a > alto, i > da { fogli.append(da..<i); da = i; y = 0 }
            y += a
        }
        fogli.append(da..<r.passi.count)
        if memoria.count > 80 { memoria.removeAll() }
        memoria[k] = fogli
        return fogli
    }

    static func fogli(_ r: Ricetta, _ m: CGSize) -> Int { r.aMano ? max(1, (r.inchiostro.keys.max() ?? 0) + 1) : r.passi.isEmpty ? 1 : 1 + passi(r, m).count }
}

struct PaginaRicettario: View {
    let modello: Cambusa
    let chiave: String
    let misura: CGSize
    let viva: Bool
    let scala: CGFloat
    let numero: (String) -> Int
    let perIndice: Int

    var body: some View {
        if chiave == "C" {
            CopertinaRicette(misura: misura).contentShape(Rectangle()).onTapGesture { modello.libro.seFermo { modello.libro.vai("I0", verso: 1) } }
        } else {
            FoglioRicette {
                if chiave == "N" { nuova } else if chiave.hasPrefix("I") { indice } else if let (i, f) = modello.ricetta(chiave) {
                    let r = modello.dati.libro[i]
                    if r.aMano { aMano(r, f) } else if f == 0 { prima(r) } else { preparazione(r, f) }
                }
                Text("\(numero(chiave))").font(Lettera.corsivo(15)).foregroundStyle(Color(hex: 0x8A7A50))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(.trailing, 20).padding(.bottom, 12).allowsHitTesting(false)
            }
        }
    }

    private var nuova: some View {
        VStack(spacing: 0) {
            Button { modello.libro.seFermo { modello.scheda = .ricetta(Ricetta(nome: ""), nuova: true) } } label: {
                Icona(Dis.piu, 34, 1.6).foregroundStyle(Color.cobalto).frame(width: 84, height: 84)
                    .overlay(Circle().strokeBorder(Color.cobalto, lineWidth: 2)).overlay(Circle().inset(by: 6).strokeBorder(Color.limone, lineWidth: 1.5)).contentShape(Circle())
            }
            .buttonStyle(Premi(scala: 0.95)).accessibilityLabel("Nuova ricetta").padding(.bottom, 18)
            Text("Nuova ricetta").font(Lettera.titolo(29)).foregroundStyle(Color.cobalto)
            Ornamento().frame(maxWidth: 210).padding(.vertical, 6)
            HStack(spacing: 10) {
                Button("Scrivi") { modello.libro.seFermo { modello.scheda = .ricetta(Ricetta(nome: ""), nuova: true) } }
                Button("A mano") { modello.libro.seFermo { modello.nuovaAMano() } }
            }
            .buttonStyle(Tasto())
        }
        .environment(\.tema, .cucina)
        .padding(.leading, 12).padding(.bottom, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var indice: some View {
        let p = Int(chiave.dropFirst()) ?? 0
        return VStack(spacing: 0) {
            Text("Indice").font(Lettera.titolo(29)).foregroundStyle(Color.cobalto).padding(.top, 8)
            Ornamento()
            ForEach(Array(modello.dati.libro.dropFirst(p * perIndice).prefix(perIndice))) { r in
                Button { modello.libro.seFermo { modello.libro.vai(Cambusa.chiave(r)) } } label: {
                    HStack(alignment: .lastTextBaseline, spacing: 7) {
                        Text(r.nome).font(Lettera.dolce(18.5)).lineLimit(1).layoutPriority(1)
                        Canvas { x, m in
                            var q = Path()
                            for i in stride(from: 1.0, to: m.width, by: 4) { q.addEllipse(in: CGRect(x: i, y: m.height - 1.7, width: 1.6, height: 1.6)) }
                            x.fill(q, with: .color(Color(hex: 0xB59A55)))
                        }
                        .frame(height: 6).frame(minWidth: 14, maxWidth: .infinity)
                        Text("\(numero(Cambusa.chiave(r)))").font(Lettera.corsivo(17)).foregroundStyle(Color.ocra)
                    }
                    .frame(height: 46).contentShape(Rectangle())
                }
                .buttonStyle(Premi(scala: 0.98))
            }
        }
        .padding(EdgeInsets(top: 14, leading: 30, bottom: 0, trailing: 20))
    }

    private func prima(_ r: Ricetta) -> some View {
        let manca = r.ingredienti.map(Dispensa.nome).filter { !$0.isEmpty && !Dispensa.ce($0, in: modello.dati.frigo) && !modello.inLista($0) }
        let due = r.ingredienti.count > 5, fitto = r.ingredienti.count > 12 || misura.height < 520
        return VStack(alignment: .leading, spacing: 0) {
            if let n = r.immagine { figura(n) }
            Text(r.nome).font(Lettera.titolo(misura.height < 520 ? 24 : 29)).foregroundStyle(Color.cobalto).lineLimit(2).minimumScaleFactor(0.75).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 7) {
                if r.persone > 0 { Text(r.persone == 1 ? "1 persona" : "\(r.persone) persone") }
                if r.persone > 0, r.minuti > 0 { Text("·") }
                if r.minuti > 0 { Text("\(r.minuti) min") }
            }
            .font(Lettera.medio(13.5)).foregroundStyle(Color(hex: 0x8A6A10)).padding(.top, 4)
            Ornamento()
            if due {
                let m = (r.ingredienti.count + 1) / 2
                HStack(alignment: .top, spacing: 14) {
                    colonna(Array(r.ingredienti.prefix(m)), fitto ? 13.5 : 15, fitto ? 2 : 4)
                    colonna(Array(r.ingredienti.dropFirst(m)), fitto ? 13.5 : 15, fitto ? 2 : 4)
                }
            } else { colonna(r.ingredienti, 16, 8) }
            Spacer(minLength: 0)
        }
        .padding(EdgeInsets(top: 14, leading: 30, bottom: 50, trailing: 20))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .bottomLeading) {
            HStack(spacing: 8) {
                if !r.ingredienti.isEmpty {
                    TastoSpesa(testo: manca.isEmpty ? "Ha tutto" : "Spesa", acceso: !manca.isEmpty, modello: modello) {
                        for n in manca.reversed() { modello.compra(n, per: r.nome) }
                        modello.avvisi.mostra(manca.count == 1 ? "1 prodotto in Spesa" : "\(manca.count) prodotti in Spesa")
                    }
                }
                if r.passi.isEmpty { modifica(r) }
            }
            .padding(.leading, 28).padding(.bottom, 10)
        }
    }

    @ViewBuilder
    private func figura(_ n: String) -> some View {
        if n.hasPrefix("v-") {
            Image(uiImage: Immagini.prendi(n)).resizable().scaledToFit().blendMode(.multiply)
                .frame(maxWidth: .infinity, maxHeight: misura.height * 0.4).layoutPriority(-1).padding(.top, -4).padding(.bottom, 2)
        } else if let i = Fototeca.mini(n, lato: 340) {
            Color.clear.overlay(Image(uiImage: i).resizable().scaledToFill()).clipped()
                .frame(maxWidth: .infinity, maxHeight: misura.height * 0.36).layoutPriority(-1)
                .padding(6).background(.white).shadow(color: Color(hex: 0x281E0A, 0.4), radius: 5, y: 4)
                .rotationEffect(.degrees(-1.2)).padding(EdgeInsets(top: 0, leading: 0, bottom: 10, trailing: 8))
        }
    }

    private func colonna(_ l: [String], _ s: CGFloat, _ sp: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: sp) {
            ForEach(Array(l.enumerated()), id: \.offset) { _, t in
                let c = Dispensa.ce(Dispensa.nome(t), in: modello.dati.frigo)
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Circle().fill(c ? Color.foglia : .clear).frame(width: 5, height: 5).overlay(Circle().stroke(c ? Color.foglia : .ocra, lineWidth: 1.2)).offset(y: -4)
                    Text(t).font(Lettera.normale(s)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func preparazione(_ r: Ricetta, _ f: Int) -> some View {
        let fogli = Tipografia.passi(r, misura)
        let s = fogli.indices.contains(f - 1) ? fogli[f - 1] : 0..<0
        return VStack(alignment: .leading, spacing: 0) {
            Text(f > 1 ? r.nome : "Preparazione").font(Lettera.corsivo(23)).foregroundStyle(Color.cobalto).lineLimit(1).minimumScaleFactor(0.7).frame(height: 28).padding(.bottom, 10)
            ForEach(Array(s), id: \.self) { i in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(i + 1)").font(Lettera.corsivo(25)).foregroundStyle(Color.ocra).frame(width: 19, height: 24, alignment: .trailing).fixedSize(horizontal: true, vertical: false)
                    Text(r.passi[i]).font(Lettera.normale(Tipografia.corpo)).lineSpacing(Tipografia.interlinea - 19.2).padding(.top, 2).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.bottom, 11)
            }
        }
        .padding(EdgeInsets(top: 14, leading: 30, bottom: 0, trailing: 20))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .bottomLeading) { modifica(r).padding(.leading, 28).padding(.bottom, 10) }
    }

    private func aMano(_ r: Ricetta, _ f: Int) -> some View {
        ZStack(alignment: .topTrailing) {
            Color.clear
            Text(r.nome).font(Lettera.corsivo(14)).foregroundStyle(Color(hex: 0xA08A52)).padding(.top, 14).padding(.trailing, 20)
                .opacity(viva && modello.penna.attiva ? 0 : 1)
            if !(viva && modello.penna.chiave == chiave), let i = Inchiostro.immagine(r.inchiostro[f], largo: r.largo, misura: misura, scala: scala) {
                Image(uiImage: i).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottomLeading) { modifica(r).padding(.leading, 28).padding(.bottom, 10) }
    }

    private func modifica(_ r: Ricetta) -> some View {
        Button { modello.libro.seFermo { modello.scheda = .ricetta(r, nuova: false) } } label: { EtichettaPagina(testo: "Modifica") }.buttonStyle(Premi(scala: 0.94))
    }
}

struct EtichettaPagina: View {
    let testo: String
    var colore: Color = .cobalto
    var body: some View {
        Text(testo).font(Lettera.forte(13)).foregroundStyle(colore).padding(.horizontal, 14).frame(height: 31).overlay(Capsule().strokeBorder(colore, lineWidth: 1.3)).contentShape(Rectangle().inset(by: -5))
    }
}

/// Un tasto che manda qualcosa in Spesa: il limone parte da qui.
struct TastoSpesa: View {
    let testo: String
    let acceso: Bool
    let modello: Cambusa
    var piccolo = false
    let azione: () -> Void
    @State private var riq = CGRect.zero

    var body: some View {
        Button {
            modello.libro.seFermo {
                modello.lancia(da: riq)
                azione()
            }
        } label: {
            if piccolo {
                Text(testo).font(Lettera.forte(12.5)).foregroundStyle(acceso ? Color.corallo : .foglia).padding(.horizontal, 12).frame(height: 29)
                    .overlay(Capsule().strokeBorder(acceso ? Color.corallo : .foglia, lineWidth: 1.3)).contentShape(Rectangle().inset(by: -6))
            } else { EtichettaPagina(testo: testo, colore: acceso ? .cobalto : .foglia) }
        }
        .buttonStyle(Premi(scala: 0.94))
        .disabled(!acceso)
        .riquadro { riq = $0 }
    }
}

struct VistaLibro: View {
    let modello: Cambusa
    let attivo: Bool
    @State private var misura = CGSize.zero
    @Environment(\.displayScale) private var scala

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Libro(regole: regole, guida: modello.libro, versione: versione, attivo: attivo)
                .background {
                    UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 5, bottomTrailingRadius: 12, topTrailingRadius: 12)
                        .fill(LinearGradient(stops: [.init(color: Color(hex: 0x0E2A66), location: 0), .init(color: Color(hex: 0x1C4796), location: 0.025), .init(color: Color(hex: 0x173C84), location: 1)], startPoint: .leading, endPoint: .trailing))
                        .shadow(color: Color(hex: 0x101C46, 0.45), radius: 9, y: 8)
                        .padding(.horizontal, -3)
                }
            Button { apriPenna() } label: {
                Icona(Dis.penna, 23, 1.7).foregroundStyle(Color.cobalto).frame(width: 50, height: 50)
                    .background(Color(hex: 0xFDF8EA, 0.94), in: Circle()).overlay(Circle().strokeBorder(Color.cobalto, lineWidth: 1.8)).shadow(color: Color.notte.opacity(0.28), radius: 6, y: 4)
            }
            .buttonStyle(Premi(scala: 0.92)).accessibilityLabel("Scrivi a mano")
            .padding(.trailing, 20).padding(.bottom, 50)
            .scaleEffect(conMatita ? 1 : 0.5).opacity(conMatita ? 1 : 0).allowsHitTesting(conMatita)
            .animation(.spring(duration: 0.26, bounce: 0.3), value: conMatita)
        }
        .padding(EdgeInsets(top: 8, leading: 11, bottom: 12, trailing: 17))
        .onAppear(perform: collega)
        .onChange(of: attivo) { _, si in
            if !si { chiudiPenna() } else if modello.pagina == "C" {
                Task {
                    try? await Task.sleep(for: .milliseconds(420))
                    if modello.parte == .libro, modello.pagina == "C" { modello.libro.accenno() }
                }
            }
        }
        .onChange(of: modello.penna.attiva) { _, si in if !si { chiudiPenna() } }
        .onChange(of: modello.apriMatita) { _, _ in apriPenna() }
    }

    private var conMatita: Bool { modello.ricetta(modello.pagina).map { modello.dati.libro[$0.indice].aMano } == true && !modello.penna.attiva }

    private var versione: Int {
        var h = Hasher()
        for r in modello.dati.libro { h.combine(r.id); h.combine(r.nome); h.combine(r.persone); h.combine(r.minuti); h.combine(r.ingredienti); h.combine(r.passi); h.combine(r.immagine) }
        h.combine(modello.dati.frigo)
        h.combine(Int(misura.width)); h.combine(Int(misura.height))
        h.combine(modello.dati.spesa.filter { !$0.preso }.map(\.nome))
        return h.finalize()
    }

    private var perIndice: Int { max(3, Int((max(300, misura.height) - 10 - 96) / 46)) }

    private func chiavi() -> [String] {
        let l = modello.dati.libro
        return ["C"] + (0..<max(1, (l.count + perIndice - 1) / perIndice)).map { "I\($0)" } + l.flatMap { r in (0..<Tipografia.fogli(r, misura)).map { Cambusa.chiave(r, $0) } } + ["N"]
    }

    private var regole: RegoleLibro {
        let m = modello, per = perIndice, s = scala
        var r = RegoleLibro(
            corrente: { m.pagina }, imposta: { m.pagina = $0 },
            passo: { k, d in
                let a = chiavi()
                guard let i = a.firstIndex(of: k) else { return nil }
                return a.indices.contains(i + d) ? a[i + d] : nil
            },
            ordine: { a, b in
                let l = chiavi()
                return (l.firstIndex(of: a) ?? 0) > (l.firstIndex(of: b) ?? 0) ? 1 : -1
            },
            pagina: { k, mis, viva in AnyView(PaginaRicettario(modello: m, chiave: k, misura: mis, viva: viva, scala: s, numero: { q in chiavi().firstIndex(of: q) ?? 0 }, perIndice: per)) },
            retro: { _ in AnyView(FoglioRicette { Color.clear }.scaleEffect(x: -1)) })
        r.rigida = { $0 == "C" }
        r.retroRigido = { _ in AnyView(RetroCopertina()) }
        r.atterrata = { k in sistema(k) }
        r.misurata = { misura = $0; if !chiavi().contains(m.pagina) { m.pagina = "C" } }
        r.salta = { t in m.penna.vuole(t) }
        r.bordo = 5
        r.raggio = 9
        r.prospettiva = 1700
        return r
    }

    private func collega() {
        let m = modello
        m.penna.comincia = { m.libro.aspetta() }
        m.penna.cambiato = { k, d in
            guard let (i, f) = m.ricetta(k) else { return }
            if d.strokes.isEmpty { m.dati.libro[i].inchiostro[f] = nil } else { m.dati.libro[i].inchiostro[f] = d.dataRepresentation() }
            m.dati.libro[i].largo = Double(m.libro.misura.width)
            m.libro.scaduta(k)
        }
    }

    private func sistema(_ k: String) {
        let m = modello, p = m.penna
        guard let (i, f) = m.ricetta(k), m.dati.libro[i].aMano else {
            p.dimentica()
            m.libro.copri(nil)
            if p.attiva { p.chiudi() }
            return
        }
        guard p.attiva || Penna.conPencil else { return }
        let r = m.dati.libro[i]
        p.mostra(k, Inchiostro.disegno(r.inchiostro[f], largo: r.largo, su: m.libro.misura.width))
        m.libro.copri(p.tela)
        m.libro.rinfresca()
    }

    private func apriPenna() {
        guard let (i, _) = modello.ricetta(modello.pagina), modello.dati.libro[i].aMano else { return }
        withAnimation(.easeOut(duration: 0.26)) { modello.penna.apri(.penna) }
        sistema(modello.pagina)
    }

    private func chiudiPenna() {
        let p = modello.penna
        if p.attiva { p.chiudi() }
        guard !Penna.conPencil || !attivo else { return }
        guard p.chiave != nil else { return }
        p.dimentica()
        modello.libro.copri(nil)
        modello.libro.rinfresca()
    }
}

/// Per scrivere o cambiare una ricetta: un ingrediente per riga, un passaggio per riga.
struct FormRicetta: View {
    let modello: Cambusa
    @State var ricetta: Ricetta
    let nuova: Bool
    // testi semplici: un campo numerico consegna il valore solo quando si chiude, e toccando Salva andrebbe perso
    @State private var persone = ""
    @State private var minuti = ""
    @State private var ingredienti = ""
    @State private var passi = ""
    @State private var scelta: PhotosPickerItem?
    @State private var galleria = false
    @State private var scatta = false
    @State private var foto: UIImage?
    @FocusState private var campo: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TitoloScheda(nuova ? "Nuova ricetta" : "Modifica")
            VStack(spacing: 10) {
                HStack(alignment: .bottom, spacing: 12) {
                    if !ricetta.aMano { tastoFoto }
                    Campo(nome: "Nome") { TextField("", text: $ricetta.nome).focused($campo, equals: 0).submitLabel(.done) }
                }
                if !ricetta.aMano {
                    HStack(spacing: 10) {
                        Campo(nome: "Persone") { TextField("", text: $persone).keyboardType(.numberPad) }
                        Campo(nome: "Minuti") { TextField("", text: $minuti).keyboardType(.numberPad) }
                    }
                    Campo(nome: "Ingredienti") { TextField("Uno per riga", text: $ingredienti, axis: .vertical).lineLimit(4...12) }
                    Campo(nome: "Preparazione") { TextField("Un passaggio per riga", text: $passi, axis: .vertical).lineLimit(4...16) }
                }
            }
            HStack(spacing: 10) {
                Button("Salva", action: salva).buttonStyle(Tasto(pieno: true)).disabled(ricetta.nome.pulita.isEmpty)
                if !nuova {
                    Button("Elimina") {
                        modello.scheda = nil
                        modello.cancella(ricetta)
                    }
                    .buttonStyle(Tasto(colore: .corallo, pieno: true))
                }
            }
            .padding(.top, 14)
        }
        .onAppear {
            persone = ricetta.persone > 0 ? "\(ricetta.persone)" : ""
            minuti = ricetta.minuti > 0 ? "\(ricetta.minuti)" : ""
            ingredienti = ricetta.ingredienti.joined(separator: "\n")
            passi = ricetta.passi.joined(separator: "\n")
        }
        .photosPicker(isPresented: $galleria, selection: $scelta, matching: .images)
        .fullScreenCover(isPresented: $scatta) { ScattoSemplice { foto = $0 }.ignoresSafeArea() }
        .onChange(of: scelta) { _, s in
            guard let s else { return }
            Task { if let d = try? await s.loadTransferable(type: Data.self), let i = UIImage(data: d) { foto = await Fototeca.riduci(i, lato: 1800) } }
        }
    }

    private var tastoFoto: some View {
        Menu {
            Button("Fotocamera") { scatta = true }
            Button("Galleria") { galleria = true }
        } label: {
            ZStack {
                if let i = foto ?? ricetta.immagine.flatMap({ $0.hasPrefix("v-") ? Immagini.prendi($0) : Fototeca.mini($0, lato: 80) }) {
                    Image(uiImage: i).resizable().scaledToFill()
                } else {
                    VStack(spacing: 1) {
                        Icona(Dis.macchina, 22, 1.6)
                        Text("Foto").font(Lettera.forte(11.5))
                    }
                    .foregroundStyle(Color.cobalto)
                }
            }
            .frame(width: 66, height: 62).clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(hex: 0x9FB0D8), style: StrokeStyle(lineWidth: 1.3, dash: [4, 3])))
        }
        .accessibilityLabel("Foto")
    }

    private func salva() {
        var r = ricetta
        r.nome = r.nome.pulita.maiuscola
        if !r.aMano {
            r.persone = min(99, Int(persone.filter(\.isNumber).prefix(4)) ?? 0)
            r.minuti = min(999, Int(minuti.filter(\.isNumber).prefix(5)) ?? 0)
            r.ingredienti = ingredienti.split(whereSeparator: \.isNewline).map { String($0).pulita }.filter { !$0.isEmpty }.map(\.maiuscola)
            r.passi = passi.split(whereSeparator: \.isNewline).map { String($0).pulita }.filter { !$0.isEmpty }.map(\.maiuscola)
        }
        if let f = foto {
            if let v = r.immagine, !v.hasPrefix("v-") { Fototeca.butta(v) }
            r.immagine = Fototeca.salva(f, lato: 1600)
        }
        modello.scheda = nil
        if let i = modello.dati.libro.firstIndex(where: { $0.id == r.id }) { modello.dati.libro[i] = r } else {
            modello.dati.libro.append(r)
            let k = Cambusa.chiave(r)
            Task {
                try? await Task.sleep(for: .milliseconds(380))
                modello.libro.vai(k)
            }
        }
        Tocco.lieve()
    }
}

/// La fotocamera di Apple, per la foto di una ricetta.
struct ScattoSemplice: UIViewControllerRepresentable {
    let presa: (UIImage) -> Void
    @Environment(\.dismiss) private var chiudi

    final class Aiuto: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let presa: (UIImage) -> Void, chiudi: () -> Void
        init(_ p: @escaping (UIImage) -> Void, _ c: @escaping () -> Void) { presa = p; chiudi = c }
        func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let i = info[.originalImage] as? UIImage {
                let consegna = presa
                Task { consegna(await Fototeca.riduci(i, lato: 1800)) }
            }
            chiudi()
        }
        func imagePickerControllerDidCancel(_ p: UIImagePickerController) { chiudi() }
    }

    func makeCoordinator() -> Aiuto { Aiuto(presa) { chiudi() } }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let c = UIImagePickerController()
        c.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        c.delegate = context.coordinator
        return c
    }

    func updateUIViewController(_ c: UIImagePickerController, context: Context) {}
}
