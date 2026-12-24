import SwiftUI

// Cucina, Scanner, Spesa, Impostazioni.

/// Il motivo leggero dietro ogni sezione.
struct Trama: View {
    let nome: String
    var forza = 0.16
    var body: some View {
        Image(uiImage: Immagini.prendi("trama-" + nome, "png", scala: 3)).resizable(resizingMode: .tile).opacity(forza).accessibilityHidden(true).allowsHitTesting(false)
    }
}

struct Pagina<C: View>: View {
    @ViewBuilder let dentro: () -> C
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) { dentro() }
                .frame(maxWidth: 660, alignment: .leading)
                .padding(EdgeInsets(top: 6, leading: 18, bottom: 20, trailing: 18))
                .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }
}

struct Sottotitolo: View {
    let testo: String
    var icona: String?
    var numero: String?
    var body: some View {
        HStack(spacing: 8) {
            if let i = icona { Icona(i, 19, 1.6).foregroundStyle(Color.cobalto) }
            Text(testo).font(Lettera.corsivo(19)).foregroundStyle(Color.notte)
            if let n = numero { Text(n).font(Lettera.forte(12)).monospacedDigit().foregroundStyle(Color.ocra).contentTransition(.numericText()) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Un campo tondo, con o senza il tasto +.
struct CampoTondo: View {
    let nome: String
    var cerca = false
    let fatto: (String) -> Void
    @State private var testo = ""
    @FocusState private var fuoco: Bool

    var body: some View {
        HStack(spacing: 8) {
            TextField(nome, text: $testo)
                .font(Lettera.normale(16)).foregroundStyle(Color.notte).focused($fuoco).submitLabel(cerca ? .search : .done).onSubmit(manda)
                .padding(.horizontal, 16).frame(height: 44)
                .background(.white, in: Capsule()).overlay(Capsule().strokeBorder(Color(hex: 0xC9D1E8), lineWidth: 1.3))
            if !cerca { Button("+", action: manda).buttonStyle(Tasto()).accessibilityLabel("Aggiungi") }
        }
    }

    private func manda() {
        let t = testo.pulita
        guard !t.isEmpty else { return }
        testo = ""
        fatto(t)
        if cerca { fuoco = false } else { fuoco = true }
    }
}

extension View {
    func cartoncino(_ r: CGFloat = 16) -> some View {
        background(.white, in: RoundedRectangle(cornerRadius: r)).overlay(RoundedRectangle(cornerRadius: r).strokeBorder(Color.velo, lineWidth: 1.2))
    }
}

// MARK: - Cucina

struct VistaCucina: View {
    let modello: Cambusa
    @State private var riq = CGRect.zero
    @State private var su = true

    var body: some View {
        let m = modello, proposte = m.proposte()
        Pagina {
            Button { m.camera = .frigo } label: { HStack(spacing: 8) { Icona(Dis.macchina, 20, 1.7); Text("Fotografa") } }
                .buttonStyle(Tasto(pieno: true)).entra(su, 0)
            CampoTondo(nome: "Cerca", cerca: true) { m.scheda = .piatto($0) }.entra(su, 1)
            HStack {
                Sottotitolo(testo: "Frigo", icona: Segno.rett(6, 3, 12, 18, 2.5) + "M6 10h12M9 6v2M9 13v3", numero: m.dati.frigo.isEmpty ? nil : "\(m.dati.frigo.count)")
                Spacer()
                if let f = m.dati.fotoFrigo, let i = Fototeca.mini(f, lato: 60) {
                    Button { apriFoto(f) } label: {
                        Image(uiImage: i).resizable().scaledToFill().frame(width: 46, height: 46).clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(hex: 0xC9D1E8), lineWidth: 1.4))
                    }
                    .buttonStyle(Premi(scala: 0.92)).accessibilityLabel("Foto del frigo").riquadro { riq = $0 }
                }
            }
            .frame(minHeight: 30).padding(.bottom, -4).entra(su, 2)
            if !m.dati.frigo.isEmpty {
                Righe(spazio: 6) {
                    ForEach(m.dati.frigo, id: \.self) { p in
                        Button { toglie(p) } label: {
                            Text(p).font(Lettera.normale(13)).padding(.horizontal, 11).frame(height: 28).background(.white, in: Capsule()).overlay(Capsule().strokeBorder(Color.velo, lineWidth: 1.2))
                        }
                        .buttonStyle(Premi(scala: 0.92)).accessibilityHint("Tocca per toglierlo dal frigo")
                    }
                }
                .entra(su, 3)
            }
            Sottotitolo(testo: "Ricette", icona: "M7 14a4 4 0 1 1 1.5-7.7a4 4 0 0 1 7 0A4 4 0 1 1 17 14v5H7zM7 17h10").padding(.top, 2).padding(.bottom, -4).entra(su, 4)
            VStack(spacing: 8) {
                ForEach(proposte, id: \.0.id) { p, n in
                    Button { m.scheda = .piatto(p.nome) } label: { riga(p, n) }.buttonStyle(Premi())
                }
            }
            .entra(su, 5)
        }
        .background { Trama(nome: "petali") }
        .foregroundStyle(Color.notte)
        .onChange(of: m.entrata) { _, _ in
            su = false
            Task { @MainActor in withAnimation { su = true } }
        }
    }

    private func riga(_ p: Piatto, _ manca: Int) -> some View {
        HStack(spacing: 12) {
            Text("\(p.minuti)′").font(Lettera.cifra(p.minuti > 99 ? 12.5 : 14)).foregroundStyle(Color.cobalto).frame(width: 42, height: 42)
                .overlay(Circle().strokeBorder(Color.cobalto, lineWidth: 1)).overlay(Circle().inset(by: 2.4).strokeBorder(Color.cobalto, lineWidth: 1))
            VStack(alignment: .leading, spacing: 1) {
                Text(p.nome).font(Lettera.titolo(18)).lineLimit(2).multilineTextAlignment(.leading)
                Text("\(p.difficolta) · \(p.ingredienti.count) ingredienti").font(Lettera.normale(12.5)).foregroundStyle(Color.nebbia)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !modello.dati.frigo.isEmpty {
                let c = manca == 0 ? Color.foglia : .corallo
                Text(manca == 0 ? "Pronta" : manca == 1 ? "1 manca" : "\(manca) mancano").font(Lettera.forte(12)).foregroundStyle(c).padding(.horizontal, 10).frame(height: 25).overlay(Capsule().strokeBorder(c, lineWidth: 1.3)).fixedSize()
            }
        }
        .padding(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 14))
        .cartoncino()
        .contentShape(Rectangle())
    }

    private func toglie(_ p: String) {
        let m = modello, prima = m.dati.frigo
        Tocco.lieve()
        withAnimation(.spring(duration: 0.3, bounce: 0.1)) { m.dati.frigo.removeAll { $0 == p } }
        m.avvisi.mostra("Tolto: " + p) { withAnimation { m.dati.frigo = prima } }
    }

    private func apriFoto(_ f: String) {
        guard let i = Fototeca.piena(f) else { return }
        modello.visore = FotoAperta(immagine: Frigo.conEtichette(i, modello.dati.etichette.filter { modello.dati.frigo.contains($0.nome) }), titolo: "Frigo", da: riq)
    }
}

/// Le parti della pagina entrano una dopo l'altra.
private struct Entra: ViewModifier {
    let su: Bool
    let n: Int
    func body(content: Content) -> some View {
        content.opacity(su ? 1 : 0).offset(y: su ? 0 : 22)
            .animation(su ? .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.5).delay(Double(n) * 0.06) : nil, value: su)
    }
}

private extension View {
    func entra(_ su: Bool, _ n: Int) -> some View { modifier(Entra(su: su, n: n)) }
}

/// La scheda di un piatto: difficoltà, tempo, ingredienti e la ricetta vera.
struct SchedaPiatto: View {
    let modello: Cambusa
    let nome: String

    var body: some View {
        let p = Piatto.cerca(nome), titolo = p?.nome ?? nome.maiuscola
        VStack(alignment: .leading, spacing: 0) {
            TitoloScheda(titolo)
            if let p {
                HStack(spacing: 8) {
                    ForEach([p.difficolta, "\(p.minuti) min"], id: \.self) { t in
                        Text(t).font(Lettera.forte(12.5)).monospacedDigit().foregroundStyle(Color.ocra).padding(.horizontal, 11).frame(height: 26).overlay(Capsule().strokeBorder(Color.ocra, lineWidth: 1.3))
                    }
                }
                .padding(.bottom, 8)
                ForEach(p.ingredienti, id: \.self) { i in
                    let lista = modello.inLista(i)
                    HStack(spacing: 10) {
                        Text(i).font(Lettera.normale(15)).frame(maxWidth: .infinity, alignment: .leading)
                        if Dispensa.ce(i, in: modello.dati.frigo) {
                            Icona("M5 12.5l4.5 4.5L19 7", 17, 2.6).foregroundStyle(Color.foglia).accessibilityLabel("Ce l'ha")
                        } else {
                            TastoSpesa(testo: lista ? "Aggiunto" : "Spesa", acceso: !lista, modello: modello, piccolo: true) { modello.compra(i, per: titolo) }
                        }
                    }
                    .frame(minHeight: 44)
                    .overlay(alignment: .bottom) { Color(hex: 0xE3E7F3).frame(height: 1) }
                }
            }
            HStack(spacing: 12) {
                Button("Apri ricetta") { if let u = Cambusa.ricettaWeb(titolo) { modello.web = PaginaWeb(url: u) } }.buttonStyle(Tasto())
                Text("Giallo Zafferano").font(Lettera.normale(12.5)).foregroundStyle(Color.nebbia)
            }
            .padding(.top, p == nil ? 4 : 16)
        }
    }
}

// MARK: - Scanner

enum Voto {
    static func colore(_ v: Int) -> Color { v >= 75 ? .foglia : v >= 50 ? .ocra : v >= 25 ? Color(hex: 0xD9761A) : .corallo }
    static func semaforo(_ l: Int) -> Color { [Color.corallo, .ocra, .foglia][max(0, min(2, l))] }
}

struct AnelloVoto: View {
    let voto: Int
    let lato: CGFloat
    let spessore: CGFloat
    let corpo: CGFloat
    @State private var p = 0.0

    var body: some View {
        let c = Voto.colore(voto)
        ZStack {
            Circle().stroke(c.opacity(0.2), lineWidth: spessore)
            Circle().trim(from: 0, to: p * Double(voto) / 100).stroke(c, style: StrokeStyle(lineWidth: spessore, lineCap: .round)).rotationEffect(.degrees(-90))
            NumeroCheSale(valore: p * Double(voto)).font(.custom("Figtree-Bold", fixedSize: corpo)).monospacedDigit().foregroundStyle(c)
        }
        .padding(spessore / 2)
        .frame(width: lato, height: lato)
        .onAppear { withAnimation(.timingCurve(0.2, 0.7, 0.2, 1, duration: 0.85)) { p = 1 } }
        .accessibilityElement()
        .accessibilityLabel("Voto \(voto) su 100")
    }
}

private struct NumeroCheSale: View, Animatable {
    var valore: Double
    nonisolated var animatableData: Double {
        get { valore }
        set { valore = newValue }
    }
    var body: some View { Text("\(Int(valore.rounded()))") }
}

struct VistaScanner: View {
    let modello: Cambusa

    var body: some View {
        let m = modello
        Pagina {
            Button { m.camera = .codice } label: {
                HStack(spacing: 8) { Icona("M4 7V5h3M20 7V5h-3M4 17v2h3M20 17v2h-3M8 8v8M11 8v8M14 8v8M17 8v8", 20, 1.7); Text("Scansiona") }
            }
            .buttonStyle(Tasto(pieno: true))
            Sottotitolo(testo: "Prodotti").padding(.top, 2).padding(.bottom, -4)
            VStack(spacing: 8) {
                ForEach(m.dati.prodotti) { p in
                    Button { m.scheda = .prodotto(p) } label: {
                        HStack(spacing: 12) {
                            AnelloVoto(voto: p.voto, lato: 46, spessore: 3, corpo: 17)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(p.nome).font(Lettera.forte(15.5)).foregroundStyle(Color.notte).lineLimit(2).multilineTextAlignment(.leading)
                                Text(Scanner.parola(p.voto)).font(Lettera.forte(12.5)).foregroundStyle(Voto.colore(p.voto))
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 10).cartoncino().contentShape(Rectangle())
                    }
                    .buttonStyle(Premi())
                }
            }
        }
        .background { Trama(nome: "scacchi", forza: 0.12) }
    }
}

struct SchedaProdotto: View {
    let modello: Cambusa
    let prodotto: Controllato

    var body: some View {
        let p = prodotto, lista = modello.inLista(p.nome)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 16) {
                AnelloVoto(voto: p.voto, lato: 76, spessore: 4, corpo: 28)
                VStack(alignment: .leading, spacing: 3) {
                    Text(p.nome).font(Lettera.titolo(22)).fixedSize(horizontal: false, vertical: true)
                    Text(([p.quantita, Scanner.parola(p.voto), "valori per 100 g"].filter { !$0.isEmpty }).joined(separator: " · ")).font(Lettera.normale(13)).foregroundStyle(Color.nebbia).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, 12)
            ForEach(p.righe, id: \.self) { r in
                HStack(spacing: 10) {
                    Circle().fill(Voto.semaforo(r.livello)).frame(width: 10, height: 10)
                    Text(r.nome).font(Lettera.normale(15))
                    Spacer()
                    Text(r.valore).font(Lettera.forte(15)).monospacedDigit()
                }
                .frame(height: 40)
                .overlay(alignment: .bottom) { Color(hex: 0xE3E7F3).frame(height: 1) }
            }
            HStack(spacing: 10) {
                TastoSpesa(testo: lista ? "Aggiunto" : "Spesa", acceso: !lista, modello: modello) { modello.compra(p.nome) }
                Spacer()
                Button("Togli") {
                    let prima = modello.dati.prodotti
                    modello.scheda = nil
                    withAnimation { modello.dati.prodotti.removeAll { $0.codice == p.codice } }
                    modello.avvisi.mostra("Tolto: " + p.nome) { withAnimation { modello.dati.prodotti = prima } }
                }
                .font(Lettera.forte(13)).foregroundStyle(Color.corallo).buttonStyle(Premi())
            }
            .padding(.top, 14)
        }
    }
}

// MARK: - Spesa

struct VistaSpesa: View {
    let modello: Cambusa
    @State private var manda: DaCondividere?
    @AppStorage("spesa-mostrata") private var mostrata = false
    @State private var cenno = 0

    var body: some View {
        let m = modello, tutti = m.dati.spesa, presi = tutti.lazy.filter(\.preso).count
        let gruppi = Dictionary(grouping: tutti) { Dispensa.reparto($0.nome) }
        Pagina {
            CampoTondo(nome: "Aggiungi") { t in for x in t.components(separatedBy: ",") { m.compra(x) } }
            if !tutti.isEmpty {
                HStack(spacing: 10) {
                    Capsule().fill(Color(hex: 0xE3E7F3)).frame(height: 7).overlay(alignment: .leading) {
                        GeometryReader { g in
                            Capsule().fill(presi == tutti.count ? Color.limone : .foglia).frame(width: g.size.width * CGFloat(presi) / CGFloat(max(1, tutti.count)))
                                .animation(.spring(duration: 0.45, bounce: 0.05), value: presi)
                        }
                    }
                    Text("\(presi) di \(tutti.count)").font(Lettera.forte(13)).monospacedDigit().foregroundStyle(Color.nebbia).contentTransition(.numericText())
                }
            }
            let soliti = m.dati.scelte.soliti.filter { !m.inLista($0) }
            if !soliti.isEmpty {
                Righe(spazio: 7) { ForEach(soliti, id: \.self) { s in Button(s) { Tocco.lieve(); m.compra(s) }.buttonStyle(Pillola(bordo: Color(hex: 0xC9D1E8), tinta: .cobalto, fondo: .white)) } }
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Dispensa.ordine.filter { gruppi[$0] != nil }, id: \.self) { g in
                    let l = (gruppi[g] ?? []).sorted { !$0.preso && $1.preso }
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text(g).font(Lettera.corsivo(17))
                        Text("\(l.filter { !$0.preso }.count)").font(Lettera.forte(12)).foregroundStyle(Color.ocra)
                    }
                    .padding(.top, 10).padding(.bottom, 4)
                    VStack(spacing: 0) {
                        ForEach(l) { x in
                            RigaSpesa(modello: m, x: x, cenno: x.id == primo(gruppi) ? cenno : 0)
                                .overlay(alignment: .bottom) { if x.id != l.last?.id { Color(hex: 0xE9ECF6).frame(height: 1) } }
                                .transition(.opacity.combined(with: .scale(scale: 0.94)))
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 16)).cartoncino()
                }
            }
            HStack(spacing: 10) {
                if tutti.count > presi { Button("Invia") { manda = DaCondividere(cose: [lista]) }.buttonStyle(Tasto()) }
                if presi > 0 {
                    Button("Svuota") {
                        let p = tutti.filter(\.preso)
                        m.togli(p, p.count == 1 ? "Tolto: " + p[0].nome : "Tolti: \(p.count) prodotti")
                    }
                    .buttonStyle(Tasto())
                }
            }
        }
        .background { Trama(nome: "onde") }
        .foregroundStyle(Color.notte)
        .sheet(item: $manda) { Condividi(cose: $0.cose).presentationDetents([.medium, .large]) }
        .onChange(of: m.parte) { _, p in
            // la prima volta il primo prodotto si sposta un attimo: fa capire che si può scorrere
            guard p == .spesa, !mostrata, !m.dati.spesa.isEmpty else { return }
            mostrata = true
            Task { try? await Task.sleep(for: .milliseconds(650)); cenno += 1 }
        }
    }

    private func primo(_ g: [String: [DaComprare]]) -> UUID? { Dispensa.ordine.compactMap { g[$0] }.first?.sorted { !$0.preso && $1.preso }.first?.id }

    private var lista: String {
        "Spesa\n" + modello.dati.spesa.filter { !$0.preso }.map { "- " + $0.nome + ($0.quanti > 1 ? " ×\($0.quanti)" : "") }.joined(separator: "\n")
    }
}

/// Una riga della spesa: si scorre a destra se preso, a sinistra per toglierlo.
struct RigaSpesa: View {
    let modello: Cambusa
    let x: DaComprare
    let cenno: Int
    @State private var dx: CGFloat = 0
    @State private var largo: CGFloat = 300
    @State private var oltre = false
    @State private var dito = Dito()
    /// Quando il dito si è mosso: alzandolo, il pulsante che sta sotto non deve scattare (su iOS 18 succedeva).
    private final class Dito { var mosso: TimeInterval = 0 }

    private func tocca(_ f: () -> Void) {
        #if DEBUG
        Prova.nota("pulsante della riga, dopo \(Int(min(9999, (CACurrentMediaTime() - dito.mosso) * 1000))) ms")
        #endif
        if CACurrentMediaTime() - dito.mosso > 2 { f() }
    }

    var body: some View {
        let q = min(1, abs(dx) / (largo * 0.32))
        HStack(spacing: 10) {
            Button { tocca { modello.spunta(x) } } label: {
                ZStack {
                    Circle().strokeBorder(x.preso ? Color.foglia : .cobalto, lineWidth: 1.6).frame(width: 26, height: 26)
                    Segno("M3 8.5l3.5 3.5L13 4.5", griglia: 16).trim(from: 0, to: x.preso ? 1 : 0).stroke(Color.foglia, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)).frame(width: 15, height: 15)
                        .animation(.easeOut(duration: 0.3), value: x.preso)
                }
                .contentShape(Rectangle().inset(by: -9))
            }
            .buttonStyle(Premi(scala: 0.88)).accessibilityLabel((x.preso ? "Rimetti " : "Preso ") + x.nome)
            Button { tocca { modello.spunta(x) } } label: {
                VStack(alignment: .leading, spacing: 0) {
                    Text(x.nome).font(Lettera.normale(15.5)).foregroundStyle(x.preso ? Color(hex: 0x9AA1B8) : .notte).lineLimit(2).multilineTextAlignment(.leading)
                        .overlay(alignment: .leading) {
                            GeometryReader { g in Rectangle().fill(Color(hex: 0x9AA1B8)).frame(width: x.preso ? g.size.width : 0, height: 1.4).position(x: x.preso ? g.size.width / 2 : 0, y: g.size.height * 0.56) }
                                .animation(.easeOut(duration: 0.34), value: x.preso)
                        }
                    if !x.per.isEmpty { Text(x.per).font(Lettera.normale(11.5)).foregroundStyle(Color(hex: 0x8A92AD)).lineLimit(1) }
                }
                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            HStack(spacing: 2) {
                conta("−", "Meno", -1)
                Text("\(x.quanti)").font(Lettera.forte(14.5)).monospacedDigit().frame(minWidth: 20)
                conta("+", "Più", 1)
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 48)
        .background(.white)
        .offset(x: dx)
        .background {
            HStack {
                Text(x.preso ? "Rimetti" : "Preso").foregroundStyle(Color.foglia).opacity(dx > 0 ? q : 0)
                Spacer()
                Text("Togli").foregroundStyle(Color.corallo).opacity(dx < 0 ? q : 0)
            }
            .font(Lettera.forte(13)).padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.ceramica)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { largo = max(100, $0) }
        .gesture(ScorriRiga { d in
            dx = d
            dito.mosso = CACurrentMediaTime()
            let o = abs(d) > largo * 0.32
            if o != oltre { oltre = o; if o { Tocco.lieve() } }
        } finisce: { v, no in
            let si = !no && (abs(dx) > largo * 0.32 || (abs(v) > 700 && v.sign == dx.sign && abs(dx) > 30))
            oltre = false
            dito.mosso = CACurrentMediaTime()
            if si, dx < 0 {
                withAnimation(.easeIn(duration: 0.17)) { dx = -largo - 20 } completion: { modello.togli([x], "Tolto: " + x.nome) }
            } else {
                withAnimation(.spring(duration: 0.3, bounce: 0.1)) { dx = 0 }
                if si { modello.spunta(x) }
            }
        } posato: { dito.mosso = 0 } altrove: { dito.mosso = CACurrentMediaTime() })
        .onChange(of: cenno) { _, c in
            guard c > 0, !UIAccessibility.isReduceMotionEnabled else { return }
            withAnimation(.easeInOut(duration: 0.38)) { dx = 46 }
            Task {
                try? await Task.sleep(for: .milliseconds(620))
                withAnimation(.easeInOut(duration: 0.45)) { dx = 0 }
            }
        }
        .accessibilityAction(named: "Togli") { modello.togli([x], "Tolto: " + x.nome) }
    }

    private func conta(_ s: String, _ n: String, _ d: Int) -> some View {
        Button {
            tocca {
                guard let i = modello.dati.spesa.firstIndex(where: { $0.id == x.id }) else { return }
                modello.dati.spesa[i].quanti = max(1, min(99, x.quanti + d))
                Tocco.lieve()
            }
        } label: {
            Text(s).font(Lettera.normale(17)).foregroundStyle(Color.cobalto).frame(width: 28, height: 28).overlay(Circle().strokeBorder(Color(hex: 0xC9D1E8), lineWidth: 1.2)).contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(Premi(scala: 0.9)).accessibilityLabel(n)
    }
}

/// Il dito di lato su una riga: ha la precedenza sullo scorrere delle sezioni.
struct ScorriRiga: UIGestureRecognizerRepresentable {
    let muove: (CGFloat) -> Void
    let finisce: (CGFloat, Bool) -> Void
    let posato: () -> Void
    let altrove: () -> Void

    func makeUIGestureRecognizer(context: Context) -> GestoSfoglio {
        let g = GestoSfoglio()
        g.soglia = 8
        g.rapporto = 1.3
        g.tolleranza = 9
        return g
    }

    func updateUIGestureRecognizer(_ g: GestoSfoglio, context: Context) {
        g.muove = muove
        g.finisce = finisce
        g.posato = posato
        g.altrove = altrove
    }
}

// MARK: - Impostazioni

struct VistaScelte: View {
    let modello: Cambusa
    @State private var nome = ""
    @FocusState private var scrive: Bool

    var body: some View {
        @Bindable var m = modello
        Pagina {
            VStack(spacing: 0) {
                riga("Nome") {
                    TextField("", text: $nome).font(Lettera.normale(16)).focused($scrive).submitLabel(.done).onSubmit { scrive = false }
                        .padding(.horizontal, 10).frame(width: 150, height: 36).overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Color(hex: 0xC9D1E8), lineWidth: 1.3))
                }
                riga("Saluto") { Interruttore(nome: "Saluto", su: $m.dati.scelte.saluto) }
                riga("Voce", Voce.comune.nome) { Interruttore(nome: "Voce", su: $m.dati.scelte.voce) }
                riga("Presentazione") { Interruttore(nome: "Presentazione", su: $m.dati.scelte.presentazione) }
                riga("Persone") {
                    HStack(spacing: 2) {
                        passo("−", "Meno", -1)
                        Text("\(m.dati.scelte.persone)").font(Lettera.forte(14.5)).monospacedDigit().frame(minWidth: 24)
                        passo("+", "Più", 1)
                    }
                }
                riga("Vibrazione", ultima: true) { Interruttore(nome: "Vibrazione", su: $m.dati.scelte.vibra) }
            }
            .cartoncino()
            Sottotitolo(testo: "Soliti").padding(.top, 2).padding(.bottom, -4)
            Righe(spazio: 7) {
                ForEach(m.dati.scelte.soliti, id: \.self) { s in
                    Button { togli(s) } label: { HStack(spacing: 8) { Text(s); Text("✕").font(.system(size: 11)).foregroundStyle(Color.corallo) } }
                        .buttonStyle(Pillola(bordo: Color(hex: 0xC9D1E8), tinta: .cobalto, fondo: .white)).accessibilityLabel("Togli " + s)
                }
            }
            CampoTondo(nome: "Aggiungi") { t in
                let n = t.maiuscola
                guard !m.dati.scelte.soliti.contains(where: { $0.piana == n.piana }) else { return }
                withAnimation(.spring(duration: 0.3, bounce: 0.1)) { m.dati.scelte.soliti.append(n) }
                Tocco.lieve()
            }
        }
        .background { Trama(nome: "petali") }
        .foregroundStyle(Color.notte)
        .onAppear { nome = m.dati.scelte.nome; Voce.comune.scegli() }
        .onChange(of: nome) { _, n in m.dati.scelte.nome = n.pulita.isEmpty ? ScelteCucina().nome : n.pulita }
        .onChange(of: scrive) { _, si in if !si { nome = m.dati.scelte.nome } }
        .onChange(of: m.dati.scelte.voce) { _, si in if !si { Voce.comune.zitta() } }
    }

    private func riga<D: View>(_ n: String, _ sotto: String = "", ultima: Bool = false, @ViewBuilder _ d: () -> D) -> some View {
        HStack(spacing: 10) {
            Text(n).font(Lettera.medio(16.5)).fixedSize()
            Spacer(minLength: 0)
            if !sotto.isEmpty { Text(sotto).font(Lettera.normale(12.5)).foregroundStyle(Color.nebbia).lineLimit(1).minimumScaleFactor(0.8) }
            d()
        }
        .padding(.horizontal, 14).frame(minHeight: 54)
        .overlay(alignment: .bottom) { if !ultima { Color(hex: 0xE6EAF5).frame(height: 1) } }
    }

    private func passo(_ s: String, _ n: String, _ d: Int) -> some View {
        Button {
            modello.dati.scelte.persone = max(1, min(12, modello.dati.scelte.persone + d))
            Tocco.lieve()
        } label: {
            Text(s).font(Lettera.normale(17)).foregroundStyle(Color.cobalto).frame(width: 30, height: 30).overlay(Circle().strokeBorder(Color(hex: 0xC9D1E8), lineWidth: 1.2)).contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(Premi(scala: 0.9)).accessibilityLabel(n)
    }

    private func togli(_ s: String) {
        let m = modello, prima = m.dati.scelte.soliti
        Tocco.lieve()
        withAnimation(.spring(duration: 0.3, bounce: 0.1)) { m.dati.scelte.soliti.removeAll { $0 == s } }
        m.avvisi.mostra("Tolto: " + s) { withAnimation { m.dati.scelte.soliti = prima } }
    }
}

// MARK: - Guida

enum Guida {
    static let testi: [(String, [String], String)] = [
        ("Dal frigo alla ricetta in tre tocchi.",
         ["Tocchi Fotografa e inquadri il frigo aperto: riconosco i prodotti e li elenco sotto Frigo. Se ne sbaglio uno, lo tocchi per toglierlo.",
          "In Ricette trova i piatti che può fare. «Pronta» vuol dire che ha tutto; altrimenti vede quanti ingredienti mancano.",
          "Tocchi una ricetta: gli ingredienti mancanti vanno nella Spesa con un tocco, e «Apri ricetta» mostra il procedimento di Giallo Zafferano.",
          "Vuole un piatto preciso? Lo scriva in Cerca, anche senza fotografare il frigo.",
          "La foto del frigo resta accanto a Frigo: la tocchi e la ingrandisca con due dita.", "Per cambiare sezione può anche scorrere il dito a destra o a sinistra."],
         "Esempio: scrive «parmigiana» in Cerca e si apre la ricetta."),
        ("Controlla la qualità di un prodotto dal codice a barre.",
         ["Tocchi Scansiona e inquadri il codice a barre sulla confezione.", "Compare il voto da 0 a 100: verde è ottimo, giallo buono, arancione mediocre, rosso scarso.",
          "Sotto il voto vede perché: zuccheri, sale, grassi saturi e additivi, ognuno con il suo colore.", "Con il tasto Spesa lo aggiunge alla lista. In Prodotti ritrova quelli già controllati."],
         "Esempio: due passate di pomodoro sullo scaffale, sceglie quella con il voto più alto."),
        ("La lista della spesa, ordinata per reparto.",
         ["Scriva un prodotto in Aggiungi e tocchi +. Oppure tocchi uno dei prodotti di sempre qui sotto.", "Ogni prodotto va da solo nel suo reparto: Ortofrutta, Latticini, Carne e pesce, Dispensa, Bevande, Casa.",
          "Con − e + cambia la quantità. Al supermercato tocchi il cerchio quando lo ha preso: la barra in alto avanza.", "Più svelto col dito: scorra il prodotto a destra se lo ha preso, a sinistra per toglierlo. Se sbaglia, tocchi Annulla.",
          "Gli ingredienti che mancano per una ricetta arrivano qui con un tocco, con il nome del piatto sotto.", "Invia manda la lista a qualcuno. Svuota toglie i prodotti già presi."],
         "Esempio: manca la ricotta salata per la Norma, la trova già in Latticini."),
        ("Le Sue ricette, in un libro da sfogliare.",
         ["Tocchi la copertina o la sfogli col dito. Dopo la copertina trova l'indice: tocchi una ricetta per aprirla.", "Con + aggiunge una ricetta: nome, foto, ingredienti e preparazione.",
          "In fondo al libro può scegliere A mano e scriverla col dito, o con la Pencil su iPad.", "Il tasto Spesa mette in lista gli ingredienti che non ha in frigo.", "Modifica cambia o elimina una ricetta. Se sbaglia, tocchi Annulla."],
         "Esempio: apre «Torta al limone», tocca Spesa e farina e burro sono in lista."),
        ("Le scelte dell'app, tutte in una pagina.",
         ["Nome è come La saluto.", "Saluto è la frase a voce quando entra. Voce è la voce dell'assistente.", "Presentazione è il piatto animato all'apertura: la spenga per entrare subito.",
          "Persone dice all'assistente per quanti cucina di solito.", "Soliti sono i prodotti di sempre che trova pronti in Spesa: ne tolga uno con ✕ o ne aggiunga."],
         "Esempio: aggiunge «Yogurt» ai Soliti e in Spesa lo mette in lista con un tocco.")
    ]
    static let assistente = "Mi parli come a una persona. Posso consigliarLe un piatto con quello che ha in frigo, aprire una ricetta, anche dal Suo libro, dirLe cosa manca e aggiungere prodotti alla spesa. Esempio: «Cosa manca per la caponata?»"
}

struct SchedaGuida: View {
    let parte: Parte
    var body: some View {
        let g = Guida.testi[parte.rawValue]
        VStack(alignment: .leading, spacing: 0) {
            TitoloScheda("Guida")
            Text(g.0).font(Lettera.normale(15)).lineSpacing(3).padding(.bottom, 10)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(g.1.enumerated()), id: \.offset) { i, t in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(i + 1).").font(Lettera.cifra(15)).foregroundStyle(Color.cobalto).frame(width: 18, alignment: .trailing)
                        Text(t).font(Lettera.normale(14.5)).lineSpacing(3.5).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Text(g.2).font(Lettera.normale(13.5)).foregroundStyle(Color.nebbia).fixedSize(horizontal: false, vertical: true).padding(.top, 12)
        }
    }
}
