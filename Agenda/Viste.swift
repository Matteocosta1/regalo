import PencilKit
import SwiftUI

// Le cinque sezioni dell'agenda.

// MARK: - Agenda

struct VistaGiorni: View {
    let modello: Modello

    var body: some View {
        let carta = modello.dati.scelte.carta
        VStack(spacing: 0) {
            Settimana(modello: modello)
            Libro(regole: regole, guida: modello.libroGiorni, versione: versione)
                .background(Taglio(carta: carta))
                .padding(.trailing, 9)
                .padding(.bottom, 3)
                .zIndex(1)
            HStack {
                Button("‹ Ieri") { modello.vai(a: Giorno.piu(modello.giorno, -1)) }.foregroundStyle(Color.blu)
                Spacer()
                Button("Oggi") { modello.vai(a: Giorno.oggi) }.foregroundStyle(Color.rosso)
                Spacer()
                Button("Domani ›") { modello.vai(a: Giorno.piu(modello.giorno, 1)) }.foregroundStyle(Color.blu)
            }
            .font(Testo.forte(12.5))
            .tracking(0.3)
            .buttonStyle(TastoPiede())
            .padding(.horizontal, 6)
        }
    }

    private var versione: Int {
        var h = Hasher()
        h.combine(modello.dati.impegni)
        h.combine(modello.dati.scelte.carta)
        return h.finalize()
    }

    private var regole: RegoleLibro {
        let m = modello
        return RegoleLibro(corrente: { m.giorno }, imposta: { m.giorno = $0 }, passo: { Giorno.piu($0, $1) }, ordine: { $0 > $1 ? 1 : -1 },
                           pagina: { k, _, _ in AnyView(PaginaGiorno(modello: m, giorno: k)) },
                           retro: { _ in AnyView(Foglio(carta: m.dati.scelte.carta) { Color.clear }.scaleEffect(x: -1)) })
    }
}

struct TastoPiede: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.padding(.horizontal, 10).frame(height: 30).contentShape(Rectangle().inset(by: -6)).opacity(c.isPressed ? 0.5 : 1)
    }
}

struct Settimana: View {
    let modello: Modello

    var body: some View {
        let lun = Giorno.piu(modello.giorno, -Giorno.posto(modello.giorno))
        HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { i in
                let k = Giorno.piu(lun, i), scelto = k == modello.giorno
                Button { modello.vai(a: k) } label: {
                    VStack(spacing: 1) {
                        Text(["L", "M", "M", "G", "V", "S", "D"][i]).font(Testo.forte(11)).foregroundStyle(scelto ? Color.blu : Color(hex: 0x6A7186))
                        Text("\(Giorno.numero(k))").font(Testo.stretto(20)).foregroundStyle(scelto ? Color.blu : .inchiostro).frame(height: 20)
                    }
                    .padding(.top, 3)
                    .padding(.bottom, 8)
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .bottom) {
                        if modello.dati.impegni.contains(where: { $0.giorno == k }) { Circle().fill(Color.rosso).frame(width: 4, height: 4).padding(.bottom, 3) }
                    }
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(scelto ? Color.blu : .clear, lineWidth: 1.3))
                    .contentShape(Rectangle())
                }
                .buttonStyle(Premi(scala: 0.93))
                .accessibilityLabel(Giorno.nome(k) + " " + Giorno.breve(k))
                .accessibilityAddTraits(scelto ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 4)
    }
}

// MARK: - Appunti

struct VistaAppunti: View {
    let modello: Modello
    @State private var misura = CGSize.zero
    @State private var scrive: Riga?
    @State private var tastiera: CGFloat = 0
    @Environment(\.displayScale) private var scala

    enum Riga { case titolo, testo }

    var body: some View {
        let carta = modello.dati.scelte.carta
        ZStack(alignment: .bottomTrailing) {
            Libro(regole: regole, guida: modello.libroAppunti, versione: versione)
                .background(Taglio(carta: carta))
                .overlay { if let r = scrive, let (i, _) = modello.appunto(modello.nota) { Scrittura(modello: modello, indice: i, prima: r) { finisci() } } }
                .padding(.trailing, 9)
                .padding(.bottom, 3)
                .padding(.top, 2)
            Button { apriPenna() } label: {
                Icona(Dis.penna, 23, 1.7).foregroundStyle(Color.blu).frame(width: 50, height: 50)
                    .background(Color.panna.opacity(0.9), in: Circle())
                    .overlay(Circle().strokeBorder(Color.blu, lineWidth: 1.8))
                    .shadow(color: Color.navy.opacity(0.3), radius: 6, y: 4)
            }
            .buttonStyle(Premi(scala: 0.92))
            .accessibilityLabel("Scrivi a mano")
            .padding(.trailing, 26)
            .padding(.bottom, 20)
            .scaleEffect(conMatita ? 1 : 0.5)
            .opacity(conMatita ? 1 : 0)
            .allowsHitTesting(conMatita)
            .animation(.spring(duration: 0.26, bounce: 0.3), value: conMatita)
        }
        .onAppear(perform: collega)
        .onDisappear { chiudiPenna(); modello.scrivendo = false }
        .onChange(of: modello.penna.attiva) { _, si in if !si { chiudiPenna() } }
        .onChange(of: modello.richiesta) { _, r in
            guard let r else { return }
            modello.richiesta = nil
            switch r {
            case .penna: apriPenna()
            case .tastiera: comincia(.testo)
            case .titolo: comincia(.titolo)
            case .fine: finisci()
            }
        }
    }

    private var conMatita: Bool { modello.appunto(modello.nota) != nil && !modello.penna.attiva && scrive == nil }

    /// L'inchiostro non entra qui: mentre si scrive la pagina non va ridisegnata.
    private var versione: Int {
        var h = Hasher()
        h.combine(modello.dati.scelte.carta)
        for a in modello.dati.appunti { h.combine(a.id); h.combine(a.foto); if scrive == nil { h.combine(a.titolo); h.combine(a.testo) } }
        h.combine(modello.dati.foto.count)
        h.combine(Int(misura.width)); h.combine(Int(misura.height))
        return h.finalize()
    }

    private var perPagina: Int { max(3, Int((max(200, misura.height) - 34) / 58)) }

    private func chiavi() -> [String] {
        let m = modello, n = max(1, (m.dati.appunti.count + perPagina - 1) / perPagina)
        return (0..<n).map { "i\($0)" } + m.dati.appunti.flatMap { a in (0..<fogli(a)).map { Modello.chiave(a, $0) } }
    }

    private func fogli(_ a: Appunto) -> Int {
        let conFoto = a.foto.map { f in modello.dati.foto.contains { $0.id == f } } ?? false
        let t = Impagina.pagine(a.testo, largo: misura.width - 74, alta: misura.height, foto: conFoto).count
        return max(t, (a.inchiostro.keys.max() ?? 0) + 1)
    }

    private var regole: RegoleLibro {
        let m = modello, per = perPagina, s = scala
        return RegoleLibro(
            corrente: { m.nota }, imposta: { m.nota = $0 },
            passo: { k, d in
                let a = chiavi()
                guard let i = a.firstIndex(of: k) else { return nil }
                return a.indices.contains(i + d) ? a[i + d] : nil
            },
            ordine: { a, b in
                let l = chiavi()
                return (l.firstIndex(of: a) ?? 0) > (l.firstIndex(of: b) ?? 0) ? 1 : -1
            },
            pagina: { k, mis, viva in
                if let (i, f) = m.appunto(k) {
                    return AnyView(PaginaAppunto(modello: m, indice: i, foglio: f, misura: mis, viva: viva, scala: s)
                        .contentShape(Rectangle())
                        .onTapGesture(coordinateSpace: .local) { p in tocca(p, mis) })
                }
                return AnyView(PaginaIndice(modello: m, pagina: Int(k.dropFirst()) ?? 0, perPagina: per) { a in m.libroAppunti.vai(Modello.chiave(a)) })
            },
            retro: { _ in AnyView(Foglio(carta: m.dati.scelte.carta) { Color.clear }.scaleEffect(x: -1)) },
            atterrata: { k in sistema(k) },
            misurata: { misura = $0; if !chiavi().contains(m.nota) { m.nota = "i0" } },
            salta: { t in m.penna.vuole(t) })
    }

    private func collega() {
        let m = modello, p = m.penna
        p.cambiato = { k, d in
            guard let (i, f) = m.appunto(k) else { return }
            if d.strokes.isEmpty { m.dati.appunti[i].inchiostro[f] = nil } else { m.dati.appunti[i].inchiostro[f] = d.dataRepresentation() }
            m.dati.appunti[i].largo = Double(m.libroAppunti.misura.width)
            m.libroAppunti.scaduta(k)
        }
        p.comincia = { m.libroAppunti.aspetta() }
        p.toccata = { q in tocca(q, m.libroAppunti.misura) }
        DispatchQueue.main.async { sistema(m.nota) }
    }

    /// Con la Pencil la tela è sempre pronta; col dito solo a penna aperta.
    private func sistema(_ k: String) {
        let m = modello, p = m.penna
        guard let (i, f) = m.appunto(k) else {
            p.dimentica()
            m.libroAppunti.copri(nil)
            if p.attiva { p.chiudi() }
            return
        }
        guard p.attiva || Penna.conPencil else { return }
        let a = m.dati.appunti[i], w = m.libroAppunti.misura.width
        p.mostra(k, Inchiostro.disegno(a.inchiostro[f], largo: a.largo, su: w))
        m.libroAppunti.copri(p.tela)
        m.libroAppunti.rinfresca()
    }

    private func apriPenna() {
        guard modello.appunto(modello.nota) != nil else { return }
        if scrive != nil { finisci() }
        withAnimation(.easeOut(duration: 0.26)) { modello.penna.apri(.penna) }
        sistema(modello.nota)
    }

    private func chiudiPenna() {
        let p = modello.penna
        if p.attiva { p.chiudi() }
        guard !Penna.conPencil || modello.sezione != .appunti else { return }
        p.dimentica()
        modello.libroAppunti.copri(nil)
        modello.libroAppunti.rinfresca()
    }

    private func tocca(_ p: CGPoint, _ mis: CGSize) {
        guard let (i, f) = modello.appunto(modello.nota), modello.libroAppunti.sta else { return }
        let a = modello.dati.appunti[i]
        if f == 0, let id = a.foto, let s = modello.dati.foto.first(where: { $0.id == id }), p.x > mis.width - 132, p.y > 62, p.y < 186 {
            modello.ingrandisci(s)
            return
        }
        comincia(p.y < 50 ? .titolo : .testo)
    }

    private func comincia(_ r: Riga) {
        guard modello.appunto(modello.nota) != nil else { return }
        if modello.penna.attiva { modello.penna.chiudi() }
        scrive = r
        modello.scrivendo = true
    }

    private func finisci() {
        guard scrive != nil else { return }
        scrive = nil
        modello.scrivendo = false
        if let (i, _) = modello.appunto(modello.nota) {
            // il testo può essersi allungato o accorciato: si resta su una pagina che esiste
            let a = modello.dati.appunti[i]
            if !chiavi().contains(modello.nota) { modello.nota = Modello.chiave(a) }
        }
        modello.libroAppunti.rinfresca()
    }
}

/// Si scrive direttamente sulla pagina, con la tastiera.
struct Scrittura: View {
    let modello: Modello
    let indice: Int
    let prima: VistaAppunti.Riga
    let fine: () -> Void
    @FocusState private var fuoco: VistaAppunti.Riga?

    var body: some View {
        @Bindable var m = modello
        let carta = modello.dati.scelte.carta
        // la foto attaccata resta al suo posto anche mentre si scrive
        let foto = m.dati.appunti.indices.contains(indice) ? m.dati.appunti[indice].foto.flatMap { f in m.dati.foto.first { $0.id == f } }.flatMap { Fototeca.mini($0.file, lato: 140) } : nil
        Foglio(carta: carta) {
            ScrollView {
                ZStack(alignment: .topLeading) {
                    Rigatura(carta: carta)
                    Verticale(carta: carta)
                    if m.dati.appunti.indices.contains(indice) {
                        VStack(alignment: .leading, spacing: 0) {
                            TextField("Titolo", text: $m.dati.appunti[indice].titolo)
                                .font(Testo.corsivo(25))
                                .foregroundStyle(Color.blu)
                                .focused($fuoco, equals: .titolo)
                                .submitLabel(.next)
                                .onSubmit { fuoco = .testo }
                                .frame(height: 32)
                                .padding(.top, 12)
                            TextField("", text: $m.dati.appunti[indice].testo, axis: .vertical)
                                .font(Testo.medio(16.5))
                                .lineSpacing(Impagina.passo - 19.8)
                                .focused($fuoco, equals: .testo)
                                .padding(.top, 14 + 5.6)
                                .padding(.trailing, foto == nil ? 0 : 122)
                                .frame(maxWidth: .infinity, alignment: .topLeading)
                            Color.clear.frame(height: 320).contentShape(Rectangle()).onTapGesture { fuoco = .testo }
                        }
                        .tint(Color.rosso)
                        .padding(.leading, 58)
                        .padding(.trailing, 16)
                    }
                    if let foto { FotoAttaccata(immagine: foto).padding(.top, 68).padding(.trailing, 18).frame(maxWidth: .infinity, alignment: .trailing).allowsHitTesting(false) }
                }
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .onAppear { fuoco = prima }
        .onChange(of: fuoco) { _, f in if f == nil { fine() } }
    }
}

// MARK: - Rubrica

struct VistaRubrica: View {
    let modello: Modello
    @State private var misura = CGSize.zero

    var body: some View {
        @Bindable var m = modello
        let carta = modello.dati.scelte.carta
        VStack(spacing: 0) {
            HStack {
                TextField("Cerca", text: $m.cerca).font(Testo.normale(16)).autocorrectionDisabled().submitLabel(.search)
                if !m.cerca.isEmpty {
                    Button { m.cerca = "" } label: { Text("✕").font(.system(size: 14)).foregroundStyle(Color.grigio).frame(width: 30, height: 30) }.accessibilityLabel("Cancella")
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(Color.panna, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.rigo, lineWidth: 1.3))
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
            Libro(regole: regole, guida: modello.libroRubrica, versione: versione)
                .background(Taglio(carta: carta))
                .padding(.trailing, 32)
                .overlay(alignment: .trailing) { Lettere(modello: modello) { vai($0) }.frame(width: 27).padding(.top, 6).padding(.bottom, 8).padding(.trailing, 3) }
                .padding(.bottom, 3)
        }
    }

    private var versione: Int {
        var h = Hasher()
        h.combine(modello.dati.rubrica)
        h.combine(modello.dati.scelte.carta)
        h.combine(modello.cerca)
        h.combine(Int(misura.height))
        return h.finalize()
    }

    private var perPagina: Int { max(2, Int((max(200, misura.height) - 66) / 56)) }

    private func chiavi() -> [String] {
        (0..<11).flatMap { g in (0..<max(1, (modello.persone(g).count + perPagina - 1) / perPagina)).map { "\(g).\($0)" } }
    }

    private func vai(_ g: Int) {
        let k = "\(g).0"
        if !modello.cerca.isEmpty { modello.cerca = ""; modello.lettera = k } else { modello.libroRubrica.vai(k) }
    }

    private var regole: RegoleLibro {
        let m = modello, per = perPagina
        return RegoleLibro(
            corrente: { m.cerca.pulita.isEmpty ? m.lettera : "?" + m.cerca.pulita }, imposta: { m.lettera = $0 },
            passo: { k, d in
                guard !k.hasPrefix("?") else { return nil }
                let a = chiavi()
                guard let i = a.firstIndex(of: k) else { return nil }
                return a.indices.contains(i + d) ? a[i + d] : nil
            },
            ordine: { a, b in
                let l = chiavi()
                return (l.firstIndex(of: a) ?? 0) > (l.firstIndex(of: b) ?? 0) ? 1 : -1
            },
            pagina: { k, _, _ in AnyView(PaginaRubrica(modello: m, chiave: k, perPagina: per)) },
            retro: { _ in AnyView(Foglio(carta: m.dati.scelte.carta) { Color.clear }.scaleEffect(x: -1)) },
            misurata: { misura = $0; if !chiavi().contains(m.lettera) { m.lettera = "0.0" } })
    }
}

/// Le lettere sul bordo, come in una rubrica vera: si toccano o ci si scorre sopra.
struct Lettere: View {
    let modello: Modello
    let vai: (Int) -> Void
    @State private var sotto: Int?

    var body: some View {
        let ora = sotto ?? (Int(modello.lettera.split(separator: ".").first ?? "0") ?? 0)
        GeometryReader { g in
            VStack(spacing: 2) {
                ForEach(0..<11, id: \.self) { i in
                    let l = Array(Modello.lettere[i]), si = i == ora, vuota = modello.persone(i).isEmpty
                    VStack(spacing: 0) { Text(String(l[0])); Text(String(l[l.count - 1])) }
                        .font(Testo.stretto(11.5))
                        .foregroundStyle(si ? Color.rosso : vuota ? Color(hex: 0xA6AEC6) : .blu)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.panna, in: UnevenRoundedRectangle(bottomTrailingRadius: 8, topTrailingRadius: 8))
                        .overlay(UnevenRoundedRectangle(bottomTrailingRadius: 8, topTrailingRadius: 8).strokeBorder(si ? Color.rosso : Color(hex: 0xCDD4E6), lineWidth: si ? 1.4 : 1))
                        .offset(x: si ? 3 : -3)
                        .animation(.spring(duration: 0.2, bounce: 0.25), value: si)
                        .accessibilityElement()
                        .accessibilityLabel(Modello.lettere[i].map(String.init).joined(separator: " "))
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { vai(i) }
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { v in
                    let i = max(0, min(10, Int(v.location.y / g.size.height * 11)))
                    if i != sotto { sotto = i; Tocco.lieve() }
                }
                .onEnded { _ in
                    if let s = sotto { vai(s) }
                    sotto = nil
                })
        }
    }
}

// MARK: - Foto

struct VistaFoto: View {
    let modello: Modello
    @State private var misura = CGSize.zero

    var body: some View {
        let carta = modello.dati.scelte.carta
        VStack(spacing: 0) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 9), GridItem(.flexible())], spacing: 9) {
                ForEach(ModoFoto.allCases) { m in
                    Button { modello.camera = m } label: {
                        HStack(spacing: 10) {
                            Icona(m.segno, 24, 1.6)
                            Text(m.nome).font(Testo.forte(15.5))
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Color.blu)
                        .padding(.horizontal, 12)
                        .frame(height: 50)
                        .background(Color.panna.opacity(0.7), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.blu, lineWidth: 1.5))
                    }
                    .buttonStyle(Premi())
                }
            }
            .padding(EdgeInsets(top: 2, leading: 14, bottom: 4, trailing: 14))
            Libro(regole: regole, guida: modello.libroFoto, versione: versione)
                .background(Taglio(carta: carta))
                .padding(.trailing, 9)
                .padding(.bottom, 3)
                .padding(.top, 7)
                .zIndex(1)
        }
    }

    private var versione: Int {
        var h = Hasher()
        h.combine(modello.dati.foto)
        h.combine(modello.dati.scelte.carta)
        h.combine(Int(misura.height))
        return h.finalize()
    }

    private var perPagina: Int { misura.height > 0 && misura.height < 230 ? 2 : misura.height > 760 ? 6 : 4 }
    private func chiavi() -> [String] { (0..<max(1, (modello.dati.foto.count + perPagina - 1) / perPagina)).map { "f\($0)" } }

    private var regole: RegoleLibro {
        let m = modello, per = perPagina
        return RegoleLibro(
            corrente: { m.pagFoto }, imposta: { m.pagFoto = $0 },
            passo: { k, d in
                let a = chiavi()
                guard let i = a.firstIndex(of: k) else { return nil }
                return a.indices.contains(i + d) ? a[i + d] : nil
            },
            ordine: { a, b in (Int(a.dropFirst()) ?? 0) > (Int(b.dropFirst()) ?? 0) ? 1 : -1 },
            pagina: { k, mis, _ in AnyView(PaginaAlbum(modello: m, pagina: Int(k.dropFirst()) ?? 0, perPagina: per, misura: mis)) },
            retro: { _ in AnyView(Foglio(carta: m.dati.scelte.carta) { Color.clear }.scaleEffect(x: -1)) },
            misurata: { misura = $0; if !chiavi().contains(m.pagFoto) { m.pagFoto = "f0" } })
    }
}

// MARK: - Impostazioni

struct VistaImpostazioni: View {
    let modello: Modello
    let serratura: Serratura
    @State private var nome = ""
    @FocusState private var scrive: Bool

    var body: some View {
        @Bindable var m = modello
        let carta = m.dati.scelte.carta
        Foglio(carta: carta) {
            ScrollView {
                VStack(spacing: 0) {
                    riga("Carta", Carta.nomi[carta]) {
                        HStack(spacing: 9) {
                            ForEach(0..<3, id: \.self) { i in
                                Button {
                                    m.dati.scelte.carta = i
                                    Tocco.lieve()
                                } label: {
                                    Image(uiImage: Carta.trama(i)).resizable(resizingMode: .tile).frame(width: 32, height: 32).clipShape(Circle())
                                        .overlay(Circle().strokeBorder(carta == i ? Color.blu : Color(hex: 0xB9B4A4), lineWidth: carta == i ? 2.6 : 1.5))
                                }
                                .buttonStyle(Premi(scala: 0.9))
                                .accessibilityLabel("Carta " + Carta.nomi[i])
                                .accessibilityAddTraits(carta == i ? .isSelected : [])
                            }
                        }
                    }
                    riga("Nome") {
                        TextField("", text: $nome).font(Testo.normale(16)).focused($scrive).submitLabel(.done).onSubmit { scrive = false }
                            .padding(.horizontal, 10).frame(width: 150, height: 36)
                            .background(.white.opacity(0.55), in: RoundedRectangle(cornerRadius: 9))
                            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Carta.riga(carta), lineWidth: 1.3))
                    }
                    riga("Saluto") { Interruttore(nome: "Saluto", su: $m.dati.scelte.saluto) }
                    riga("Voce", Voce.comune.nome) { Interruttore(nome: "Voce", su: $m.dati.scelte.voce) }
                    riga("Avviso") {
                        HStack(spacing: 6) {
                            ForEach([(10, "10 min"), (30, "30 min"), (60, "1 ora")], id: \.0) { v, t in
                                let si = m.dati.scelte.avviso == v
                                Button(t) { m.dati.scelte.avviso = v; Tocco.lieve() }
                                    .font(Testo.forte(13.5)).foregroundStyle(si ? Color.blu : Color(hex: 0x6A7186))
                                    .padding(.horizontal, 10).frame(height: 34)
                                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(si ? Color.blu : Color(hex: 0xC5CBDB), lineWidth: 1.4))
                                    .buttonStyle(Premi(scala: 0.93))
                                    .accessibilityAddTraits(si ? .isSelected : [])
                            }
                        }
                        .fixedSize()
                    }
                    riga(Serratura.nomeAccesso) { Interruttore(nome: Serratura.nomeAccesso, su: $m.dati.scelte.volto) }
                    riga("Codice") { Button("Cambia") { m.scheda = .nuovoCodice }.buttonStyle(Tasto(stretto: true)) }
                    riga("Vibrazione") { Interruttore(nome: "Vibrazione", su: $m.dati.scelte.vibra) }
                }
                .padding(.top, 2)
                .padding(.trailing, 16)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .background(alignment: .leading) { Verticale(carta: carta) }
        }
        .background(Taglio(carta: carta))
        .padding(.trailing, 9)
        .padding(.bottom, 3)
        .padding(.top, 4)
        .onAppear { nome = m.dati.scelte.nome; Voce.comune.scegli() }
        .onChange(of: nome) { _, n in m.dati.scelte.nome = n.pulita.isEmpty ? Scelte().nome : n.pulita }
        .onChange(of: scrive) { _, si in if !si { nome = m.dati.scelte.nome } }
        .onChange(of: m.dati.scelte.voce) { _, si in if !si { Voce.comune.zitta() } }
    }

    private func riga<D: View>(_ n: String, _ sotto: String = "", @ViewBuilder _ d: () -> D) -> some View {
        HStack(spacing: 10) {
            Text(n).font(Testo.stretto(20)).fixedSize()
            Spacer(minLength: 0)
            if !sotto.isEmpty { Text(sotto).font(Testo.normale(12.5)).foregroundStyle(Color(hex: 0x6A7186)).lineLimit(1).minimumScaleFactor(0.8) }
            d()
        }
        .padding(.leading, 60)
        .frame(minHeight: 56)
        .overlay(alignment: .bottom) { Carta.riga(modello.dati.scelte.carta).frame(height: 1) }
    }
}
