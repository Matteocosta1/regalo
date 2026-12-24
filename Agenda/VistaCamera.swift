import SwiftUI
import Translation

/// La fotocamera dell'agenda: quattro modi, si cambia toccando o scorrendo; il risultato sale dal basso.
struct VistaCamera: View {
    let modello: Modello
    var inizio: ModoFoto?
    var salvata: FotoSalvata?

    enum Fase { case mira, lavora, risultato }

    @State private var obiettivo = Obiettivo()
    @State private var modo: ModoFoto = .riconosci
    @State private var fase: Fase = .mira
    @State private var immagine: UIImage?
    @State private var tradotta: UIImage?
    @State private var lampo = 0.0
    @State private var scorri: CGFloat = 0
    @State private var larghezze: [ModoFoto: CGFloat] = [:]
    @State private var riquadro: CGRect?
    @State private var mostraRiquadro = false
    @State private var passata = false
    @State private var righe: [CGRect] = []
    @State private var accese = 0
    @State private var foto: FotoSalvata?
    @State private var fresca = false
    @State private var messaggio = ""
    @State private var testo = ""
    @State private var confine: CGFloat = 1
    @State private var altaScheda: CGFloat = 0
    @State private var richiesta: TranslationSession.Configuration?
    @State private var blocchi: [Lettura.Riga] = []
    @State private var turno = 0
    @State private var web: PaginaWeb?
    @State private var manda: DaCondividere?
    @State private var copiato = false
    @State private var riq = CGRect.zero
    @Environment(\.openURL) private var apriURL

    var body: some View {
        GeometryReader { g in
            let su = g.safeAreaInsets.top, giu = Schermo.sotto, tastiera = max(0, g.safeAreaInsets.bottom - giu)
            let alto = max(58, su + 46), basso: CGFloat = 146 + max(12, giu)
            let area = CGSize(width: g.size.width, height: max(100, g.size.height + su + giu + tastiera - alto - basso))
            let libera = g.size.height + su + giu - altaScheda - alto - 14
            let k = fase == .risultato ? min(1, max(0.2, libera / area.height)) : 1
            ZStack(alignment: .top) {
                Color(hex: 0x0D0F14)
                quadro(area)
                    .frame(width: area.width, height: area.height)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .riquadro { riq = $0 }
                    .overlay(alignment: .topTrailing) { ingrandisci }
                    .scaleEffect(k, anchor: .top)
                    .padding(.top, alto)
                    .animation(.spring(duration: 0.42, bounce: 0.08), value: k)
                comandi(basso, giu)
                testa(max(14, su - 2))
                if fase == .risultato, let f = foto {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        scheda(f, giu)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { altaScheda = $0 }
                            .padding(.bottom, tastiera)
                    }
                    .transition(.move(edge: .bottom))
                }
            }
            .ignoresSafeArea()
        }
        .background(Color(hex: 0x0D0F14).ignoresSafeArea())
        .foregroundStyle(.white)
        .task { await parti() }
        .onDisappear {
            turno += 1
            obiettivo.spegni()
            Voce.comune.zitta()
        }
        .translationTask(richiesta) { s in await traduci(s) }
        .sheet(item: $web) { Navigatore(url: $0.url, tinta: UIColor(Color.blu)).ignoresSafeArea() }
        .sheet(item: $manda) { Condividi(cose: $0.cose).presentationDetents([.medium, .large]) }
    }

    // MARK: Pezzi dello schermo

    @ViewBuilder
    private func quadro(_ m: CGSize) -> some View {
        ZStack {
            Color(hex: 0x1A1D26)
            if let i = immagine {
                Image(uiImage: i).resizable().aspectRatio(contentMode: fase == .mira || modo == .riconosci ? .fill : .fit)
                    .frame(width: m.width, height: m.height)
                    .transition(.opacity)
                if let t = tradotta { confronto(i, t, m) }
            } else if obiettivo.stato == .pronto {
                Anteprima(obiettivo: obiettivo).transition(.opacity)
            } else if obiettivo.stato == .negato {
                VStack(spacing: 14) {
                    Text("La fotocamera è spenta per questa app.").font(Testo.medio(16)).multilineTextAlignment(.center)
                    Button("Impostazioni") { if let u = URL(string: UIApplication.openSettingsURLString) { apriURL(u) } }.buttonStyle(Tasto(colore: .white))
                }
                .padding(30)
            }
            if let r = riquadro {
                let d = mostraRiquadro ? CGRect(x: r.minX * m.width, y: r.minY * m.height, width: r.width * m.width, height: r.height * m.height) : CGRect(origin: .zero, size: m).insetBy(dx: 10, dy: 10)
                Angoli().stroke(Color(hex: 0xFFD84D), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .frame(width: d.width, height: d.height).position(x: d.midX, y: d.midY)
            }
            if modo == .trascrivi, let i = immagine {
                let v = adatta(i, m)
                ForEach(Array(righe.enumerated()), id: \.offset) { n, r in
                    RoundedRectangle(cornerRadius: 4).fill(Color.blu.opacity(0.24))
                        .frame(width: n < accese ? r.width * v.width : 0, height: r.height * v.height)
                        .position(x: v.minX + (r.minX + (n < accese ? r.width / 2 : 0)) * v.width, y: v.minY + r.midY * v.height)
                }
            }
            if fase == .lavora, modo == .scansiona || modo == .traduci {
                LinearGradient(stops: [.init(color: Color(hex: 0xFFD84D, 0), location: 0), .init(color: Color(hex: 0xFFD84D, 0.34), location: 0.92), .init(color: Color(hex: 0xFFD84D), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 80)
                    .position(x: m.width / 2, y: passata ? m.height + 60 : -50)
                    .onAppear { withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: false)) { passata = true } }
                    .onDisappear { passata = false }
            }
            Color.white.opacity(lampo).allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .simultaneousGesture(cambio, isEnabled: fase == .mira)
    }

    private func adatta(_ i: UIImage, _ m: CGSize) -> CGRect {
        let k = min(m.width / max(1, i.size.width), m.height / max(1, i.size.height)), w = i.size.width * k, h = i.size.height * k
        return CGRect(x: (m.width - w) / 2, y: (m.height - h) / 2, width: w, height: h)
    }

    /// Originale e traduzione a confronto: si trascina la linea.
    private func confronto(_ i: UIImage, _ t: UIImage, _ m: CGSize) -> some View {
        let v = adatta(i, m), x = v.minX + v.width * confine
        return ZStack {
            Image(uiImage: t).resizable().scaledToFit().frame(width: m.width, height: m.height)
                .mask(alignment: .leading) { Rectangle().frame(width: max(0, x)) }
            Rectangle().fill(Color.rosso).frame(width: 2, height: v.height + 12).position(x: x, y: v.midY)
            Text("‹ ›").font(Testo.forte(15)).foregroundStyle(Color.rosso).frame(width: 40, height: 40)
                .background(Color.panna, in: Circle()).overlay(Circle().strokeBorder(Color.rosso, lineWidth: 1.6))
                .position(x: x, y: v.midY)
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { confine = max(0, min(1, ($0.location.x - v.minX) / v.width)) })
    }

    private var ingrandisci: some View {
        Button {
            guard let i = tradotta != nil && confine > 0.5 ? tradotta : immagine else { return }
            modello.visore = FotoAperta(immagine: i, titolo: foto?.nome ?? "", da: riq)
        } label: {
            Icona(Dis.ingrandisci, 18, 1.8).frame(width: 40, height: 40)
                .background(Color(hex: 0x0D0F14, 0.55), in: Circle()).overlay(Circle().strokeBorder(.white, lineWidth: 1.4))
        }
        .accessibilityLabel("Ingrandisci")
        .padding(10)
        .opacity(fase == .risultato ? 1 : 0)
    }

    private func testa(_ su: CGFloat) -> some View {
        HStack {
            Button { esci() } label: {
                Text("✕").font(.system(size: 18)).frame(width: 40, height: 40).background(Color(hex: 0x0D0F14, 0.4), in: Circle()).overlay(Circle().strokeBorder(.white, lineWidth: 1.6))
            }
            .accessibilityLabel("Chiudi")
            Spacer()
            Text(modo.nome.uppercased()).font(Testo.forte(13)).tracking(1.8)
        }
        .padding(.horizontal, 16)
        .padding(.top, su)
    }

    private func comandi(_ alta: CGFloat, _ giu: CGFloat) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(spacing: 14) {
                striscia
                Button { Task { await scatta() } } label: {
                    Circle().strokeBorder(.white, lineWidth: 3).frame(width: 70, height: 70).overlay(Circle().strokeBorder(.white, lineWidth: 1.8).frame(width: 54, height: 54))
                }
                .buttonStyle(Premi(scala: 0.9))
                .accessibilityLabel("Scatta")
                .disabled(fase != .mira || (obiettivo.stato != .pronto && !finto))
            }
            .padding(.top, 14)
            .frame(height: alta, alignment: .top)
        }
        .opacity(fase == .mira ? 1 : 0)
        .offset(y: fase == .mira ? 0 : 24)
        .allowsHitTesting(fase == .mira)
        .animation(.easeOut(duration: 0.22), value: fase)
    }

    /// I quattro modi, con quello scelto sempre al centro.
    private var striscia: some View {
        let tutti = ModoFoto.allCases, spazio: CGFloat = 24
        let w = tutti.map { larghezze[$0] ?? 70 }
        let i = tutti.firstIndex(of: modo) ?? 0
        let totale = w.reduce(0, +) + spazio * CGFloat(tutti.count - 1)
        let centro = w.prefix(i).reduce(0, +) + spazio * CGFloat(i) + w[i] / 2
        return HStack(spacing: spazio) {
            ForEach(tutti) { m in
                Button { cambia(m) } label: {
                    Text(m.nome).font(Testo.forte(15)).foregroundStyle(m == modo ? Color(hex: 0xFFD84D) : .white.opacity(0.6)).frame(height: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .fixedSize()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { larghezze[m] = $0 }
            }
        }
        .offset(x: totale / 2 - centro + scorri)
        .animation(.spring(duration: 0.3, bounce: 0.1), value: modo)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .simultaneousGesture(cambio)
    }

    private var cambio: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { scorri = $0.translation.width * 0.45 }
            .onEnded { v in
                let i = ModoFoto.allCases.firstIndex(of: modo) ?? 0
                withAnimation(.spring(duration: 0.3, bounce: 0.1)) {
                    scorri = 0
                    if abs(v.translation.width) > 45, abs(v.translation.width) > abs(v.translation.height) {
                        cambia(ModoFoto.allCases[max(0, min(3, i + (v.translation.width < 0 ? 1 : -1)))])
                    }
                }
            }
    }

    private func cambia(_ m: ModoFoto) {
        guard m != modo else { return }
        modo = m
        Tocco.lieve()
    }

    // MARK: Risultato

    private func scheda(_ f: FotoSalvata, _ giu: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(f.nome.uppercased()).font(Testo.corsivo(27)).foregroundStyle(Color.blu).lineLimit(2).minimumScaleFactor(0.8)
            Text((f.modo == .scansiona ? "PDF, 1 pagina · " : f.lingua.isEmpty ? "" : f.lingua + " · ") + Giorno.breve(f.giorno))
                .font(Testo.normale(13)).foregroundStyle(Color.grigio).padding(.top, 3).padding(.bottom, 10)
            if !messaggio.isEmpty { Text(messaggio).font(Testo.normale(15.5)).padding(.bottom, 13) }
            switch f.modo {
            case .riconosci:
                if !f.dati.isEmpty {
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 5) {
                        ForEach(f.dati, id: \.self) { d in
                            GridRow {
                                Text(d.nome).foregroundStyle(Color.grigio)
                                Text(d.valore).font(Testo.forte(15))
                            }
                        }
                    }
                    .font(Testo.normale(15)).padding(.bottom, 14)
                }
                if !f.ricerca.isEmpty {
                    HStack(spacing: 10) {
                        Button("Web") { cerca(f.ricerca) }
                        Button("Prezzi") { cerca(f.ricerca + " prezzo") }
                    }
                    .buttonStyle(Tasto(pieno: true)).padding(.bottom, 10)
                }
                HStack(spacing: 10) { inAppunti(f); togli(f) }
            case .trascrivi:
                TextEditor(text: $testo).font(Testo.normale(16)).lineSpacing(4).scrollContentBackground(.hidden).frame(height: 112).padding(.horizontal, 8).padding(.vertical, 4)
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.rigo, lineWidth: 1.3)).padding(.bottom, 12)
                    .onChange(of: testo) { _, t in riscrivi(f, t) }
                HStack(spacing: 10) {
                    inAppunti(f)
                    Button(copiato ? "Copiato" : "Copia") {
                        UIPasteboard.general.string = testo
                        copiato = true
                        Task { try? await Task.sleep(for: .seconds(1.5)); copiato = false }
                    }
                    .buttonStyle(Tasto(pieno: true))
                    togli(f)
                }
            case .traduci:
                if !testo.isEmpty {
                    ScrollView { Text(testo).font(Testo.normale(15.5)).lineSpacing(3.5).frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled) }
                        .frame(maxHeight: 128).fixedSize(horizontal: false, vertical: true).padding(.bottom, 13)
                }
                HStack(spacing: 10) {
                    inAppunti(f)
                    if !testo.isEmpty { Button("Leggi") { Voce.comune.di(testo) }.buttonStyle(Tasto(pieno: true)) }
                    togli(f)
                }
            case .scansiona:
                HStack(spacing: 10) {
                    Button("Condividi") { if let i = immagine, let u = Lettura.pdf(i, nome: f.nome) { manda = DaCondividere(cose: [u]) } }.buttonStyle(Tasto(pieno: true))
                    inAppunti(f)
                    togli(f)
                }
            }
        }
        .foregroundStyle(Color.inchiostro)
        .padding(EdgeInsets(top: 16, leading: 18, bottom: max(18, giu + 4), trailing: 18))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.panna)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20, style: .continuous))
    }

    private func inAppunti(_ f: FotoSalvata) -> some View {
        let gia = modello.dati.appunti.contains { $0.foto == f.id }
        return Button(gia ? "Salvato" : "Appunti") {
            let dettagli = f.dati.map { $0.nome + ": " + $0.valore }.joined(separator: "\n")
            modello.dati.appunti.insert(Appunto(titolo: f.nome, testo: testo.isEmpty ? dettagli : testo, giorno: Giorno.oggi, foto: f.id), at: 0)
            Tocco.lieve()
        }
        .buttonStyle(Tasto(pieno: true)).disabled(gia)
    }

    @ViewBuilder
    private func togli(_ f: FotoSalvata) -> some View {
        if !fresca {
            Button("Elimina") {
                modello.elimina(f)
                esci()
            }
            .buttonStyle(Tasto(colore: .rosso, pieno: true))
        }
    }

    private func riscrivi(_ f: FotoSalvata, _ t: String) {
        guard let i = modello.dati.foto.firstIndex(where: { $0.id == f.id }), modello.dati.foto[i].testo != t else { return }
        modello.dati.foto[i].testo = t
        if let n = modello.dati.appunti.firstIndex(where: { $0.foto == f.id }) { modello.dati.appunti[n].testo = t }
    }

    private func cerca(_ q: String) {
        var c = URLComponents(string: "https://www.google.com/search")!
        c.queryItems = [URLQueryItem(name: "q", value: q)]
        if let u = c.url { web = PaginaWeb(url: u) }
    }

    // MARK: Lavoro

    private var finto: Bool {
        #if DEBUG
        Prova.attiva
        #else
        false
        #endif
    }

    private func parti() async {
        if let f = salvata {
            modo = f.modo
            foto = f
            testo = f.testo
            // subito la copia piccola, poi quella intera quando è pronta
            immagine = Fototeca.mini(f.file, lato: 260)
            confine = 0.7
            withAnimation(.spring(duration: 0.42, bounce: 0.05)) { fase = .risultato }
            if let i = await Fototeca.apri(f.file) { immagine = i }
            if let t = f.tradotta { tradotta = await Fototeca.apri(t) }
            return
        }
        if let i = inizio { modo = i }
        await obiettivo.accendi()
    }

    private func esci() {
        turno += 1
        Voce.comune.zitta()
        withAnimation(.easeOut(duration: 0.22)) {
            modello.camera = nil
            modello.mostrata = nil
        }
    }

    private func scatta() async {
        guard fase == .mira else { return }
        turno += 1
        let mio = turno
        Tocco.lieve()
        fase = .lavora
        lampo = 0.95
        withAnimation(.easeOut(duration: 0.38)) { lampo = 0 }
        var presa = await obiettivo.scatta()
        #if DEBUG
        if finto { presa = modello.dati.foto.first { $0.modo == modo }.flatMap { Fototeca.piena($0.file) } }
        #endif
        guard mio == turno else { return }
        guard let p = presa else { fase = .mira; return }
        let i = await p.ritaglio(riq.height > 0 ? riq.width / riq.height : 0.75)
        guard mio == turno else { return }
        immagine = i
        obiettivo.spegni()
        messaggio = ""
        testo = ""
        switch modo {
        case .riconosci: await riconosci(i, mio)
        case .scansiona: await scansiona(i, mio)
        case .trascrivi: await trascrivi(i, mio)
        case .traduci: await leggiPerTradurre(i, mio)
        }
    }

    private func salva(_ f: FotoSalvata, _ i: UIImage, tradotta t: UIImage? = nil, frase: String) async {
        let mio = turno
        var f = f
        f.file = await Fototeca.metti(i)
        if let t { f.tradotta = await Fototeca.metti(t) }
        guard mio == turno else {
            // chiusa mentre si salvava
            Fototeca.butta(f.file)
            if let x = f.tradotta { Fototeca.butta(x) }
            return
        }
        modello.dati.foto.insert(f, at: 0)
        modello.pagFoto = "f0"
        foto = f
        testo = f.testo
        fresca = true
        withAnimation(.spring(duration: 0.42, bounce: 0.05)) { fase = .risultato }
        if !frase.isEmpty { modello.parla(frase) }
    }

    private func riconosci(_ i: UIImage, _ mio: Int) async {
        let r = await Lettura.soggetto(i)
        guard mio == turno else { return }
        riquadro = r
        withAnimation(.spring(duration: 0.75, bounce: 0.15)) { mostraRiquadro = true }
        var f = FotoSalvata(modo: .riconosci, giorno: Giorno.oggi, file: "", nome: "Foto")
        var frase = ""
        do {
            let o = try await Servizio.riconosci(i)
            f.nome = o.nome.maiuscola
            f.dati = o.dati.prefix(4).map { .init(nome: $0.nome, valore: $0.valore) }
            f.ricerca = o.ricerca
            frase = o.frase
        } catch {
            messaggio = Servizio.spiega(error)
            try? await Task.sleep(for: .milliseconds(700))
        }
        guard mio == turno else { return }
        await salva(f, i, frase: frase)
    }

    private func scansiona(_ i: UIImage, _ mio: Int) async {
        async let pausa: Void? = try? Task.sleep(for: .milliseconds(1100))
        let d = await Lettura.documento(i) ?? i
        let nome = Lettura.titolo(await Lettura.righe(d)) ?? "Documento"
        _ = await pausa
        guard mio == turno else { return }
        withAnimation(.easeInOut(duration: 0.35)) { immagine = d }
        await salva(FotoSalvata(modo: .scansiona, giorno: Giorno.oggi, file: "", nome: nome), d, frase: "Documento salvato.")
    }

    private func trascrivi(_ i: UIImage, _ mio: Int) async {
        let r = await Lettura.righe(i)
        guard mio == turno else { return }
        righe = r.map(\.dove)
        for n in 0..<min(r.count, 14) {
            withAnimation(.easeOut(duration: 0.3)) { accese = n + 1 }
            try? await Task.sleep(for: .milliseconds(90))
            guard mio == turno else { return }
        }
        accese = r.count
        var t = r.map(\.testo).joined(separator: "\n")
        let sicura = r.isEmpty ? 0 : r.map(\.certezza).reduce(0, +) / Float(r.count)
        if sicura < 0.55, Servizio.collegato, let x = try? await Servizio.trascrivi(i), !x.isEmpty { t = x }
        guard mio == turno else { return }
        if t.isEmpty { messaggio = "Non trovo testo in questa foto." }
        let prima = t.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        let nome = prima.isEmpty ? "Foto" : prima.count > 34 ? String(prima.prefix(32)) + "…" : prima
        withAnimation(.easeOut(duration: 0.3)) { righe = [] }
        await salva(FotoSalvata(modo: .trascrivi, giorno: Giorno.oggi, file: "", nome: nome, testo: t), i, frase: t.isEmpty ? "" : "Ecco il testo.")
    }

    private func leggiPerTradurre(_ i: UIImage, _ mio: Int) async {
        let r = await Lettura.righe(i)
        guard mio == turno else { return }
        blocchi = Lettura.blocchi(r)
        let tutto = blocchi.map(\.testo).joined(separator: ". ")
        guard !blocchi.isEmpty else { await fallisci(i, "Non trovo testo in questa foto."); return }
        let l = Lettura.lingua(tutto)
        if l == "it" { await fallisci(i, "Il testo è già in italiano."); return }
        let c = TranslationSession.Configuration(source: l.map { Locale.Language(identifier: $0) }, target: Locale.Language(identifier: "it"))
        if richiesta == nil { richiesta = c } else { richiesta = c; richiesta?.invalidate() }
    }

    private func fallisci(_ i: UIImage, _ m: String) async {
        messaggio = m
        await salva(FotoSalvata(modo: .traduci, giorno: Giorno.oggi, file: "", nome: "Foto"), i, frase: m)
    }

    /// La traduzione la fa il telefono, con le lingue di Apple: la prima volta chiede di scaricarle.
    private func traduci(_ s: TranslationSession) async {
        guard fase == .lavora, let i = immagine else { return }
        let mio = turno, b = blocchi
        do {
            let r = try await s.translations(from: b.enumerated().map { TranslationSession.Request(sourceText: $1.testo, clientIdentifier: "\($0)") })
            guard mio == turno else { return }
            var nuovi = b.map(\.testo)
            for x in r { if let n = x.clientIdentifier.flatMap({ Int($0) }), nuovi.indices.contains(n) { nuovi[n] = x.targetText } }
            let coppie = zip(b, nuovi).map { ($0.dove, $1) }
            let dipinta = await Task.detached(priority: .userInitiated) { Lettura.ridipingi(i, coppie) }.value
            guard mio == turno else { return }
            tradotta = dipinta
            confine = 0
            let lingua = s.sourceLanguage?.languageCode.flatMap { Locale(identifier: "it").localizedString(forLanguageCode: $0.identifier) }
            let da = lingua.map { ("aeiou".contains($0.prefix(1)) ? "Dall'" : "Dal ") + $0 } ?? ""
            let nome = nuovi.first.map { $0.count > 34 ? String($0.prefix(32)) + "…" : $0 } ?? "Traduzione"
            let bello = nome == nome.uppercased() ? nome.lowercased().maiuscola : nome
            await salva(FotoSalvata(modo: .traduci, giorno: Giorno.oggi, file: "", nome: bello, testo: nuovi.joined(separator: "\n"), lingua: da), i, tradotta: dipinta, frase: "Ecco la traduzione. Gliela leggo?")
            guard mio == turno else { return }
            withAnimation(.easeOut(duration: 0.9)) { confine = 1 }
            try? await Task.sleep(for: .seconds(1.3))
            guard mio == turno else { return }
            withAnimation(.spring(duration: 0.5)) { confine = 0.7 }
        } catch {
            guard mio == turno else { return }
            await fallisci(i, "Non sono riuscito a tradurre. Riprovi.")
        }
    }
}

/// I quattro angoli gialli attorno all'oggetto riconosciuto.
struct Angoli: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let l: CGFloat = 28
        for (x, y, a, b) in [(r.minX, r.minY, l, l), (r.maxX, r.minY, -l, l), (r.maxX, r.maxY, -l, -l), (r.minX, r.maxY, l, -l)] {
            p.move(to: CGPoint(x: x + a, y: y))
            p.addLine(to: CGPoint(x: x, y: y))
            p.addLine(to: CGPoint(x: x, y: y + b))
        }
        return p
    }
}
