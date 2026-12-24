import SwiftUI

@main
struct CucinaApp: App {
    var body: some Scene {
        WindowGroup {
            Radice().preferredColorScheme(.light)
        }
    }
}

struct Radice: View {
    @State private var modello = Cambusa()
    @State private var presentata = false
    @Environment(\.scenePhase) private var fase

    var body: some View {
        @Bindable var m = modello
        let _ = m.web
        ZStack {
            Color.ceramica.ignoresSafeArea()
            Interno(modello: m).ignoresSafeArea(.keyboard).accessibilityHidden(m.intro)
            if let c = m.camera { VistaObiettivo(modello: m, uso: c).transition(.opacity).zIndex(2) }
            SchedeCucina(modello: m).zIndex(3)
            ZStack { ForEach(m.voli) { v in Limone(volo: v) { m.voli.removeAll { $0.id == v.id }; m.salto += 1; Tocco.lieve() } } }.ignoresSafeArea().zIndex(4)
            if m.intro {
                Presentazione(arrivo: { m.piattoTesta }, entra: {
                    m.parte = .cucina
                    m.entrata += 1
                }, finita: {
                    m.intro = false
                    presentata = true
                    m.benvenuto()
                })
                .ignoresSafeArea().zIndex(5)
            }
            if let f = m.visore { Visore(foto: f) { m.visore = nil }.ignoresSafeArea().zIndex(6) }
        }
        .modifier(Schermo.Misura())
        .environment(\.tema, .cucina)
        .animation(.easeOut(duration: 0.22), value: m.camera)
        .sheet(item: $m.web) { Navigatore(url: $0.url, tinta: UIColor(Color.cobalto)).ignoresSafeArea() }
        .onAppear {
            #if DEBUG
            Prova.sentinella()
            if Prova.attiva { prova(); return }
            #endif
            if !m.intro, !presentata { presentata = true; m.entrata += 1; m.benvenuto() }
        }
        .onChange(of: fase) { _, f in if f == .background { m.salvaSubito(); Voce.comune.zitta() } }
    }

    #if DEBUG
    private func prova() {
        let m = modello, n = Prova.nome ?? ""
        if n == "piatto" { return }
        m.intro = false
        func poi(_ s: Double, _ f: @escaping @MainActor () -> Void) { Task { try? await Task.sleep(for: .seconds(s)); f() } }
        switch n {
        case "piatto-libero": m.dati.frigo = []; m.dati.fotoFrigo = nil
        case "scanner": poi(0.6) { m.vai(.scanner) }
        case "spesa": poi(0.6) { m.vai(.spesa) }
        case "libro": poi(0.6) { m.vai(.libro) }
        case "indice": m.pagina = "I0"; poi(0.6) { m.vai(.libro) }
        case "ricetta": m.pagina = Cambusa.chiave(m.dati.libro[0]); poi(0.6) { m.vai(.libro) }
        case "preparazione": m.pagina = Cambusa.chiave(m.dati.libro[1], 1); poi(0.6) { m.vai(.libro) }
        case "nuova": m.pagina = "N"; poi(0.6) { m.vai(.libro) }
        case "apre": poi(0.6) { m.vai(.libro) }; poi(3.2) { m.libro.posa(0.3) }
        case "sfoglia": m.pagina = Cambusa.chiave(m.dati.libro[0]); poi(0.6) { m.vai(.libro) }; poi(3.2) { m.libro.posa(0.4) }
        case "retro": poi(0.6) { m.vai(.libro) }; poi(3.2) { m.libro.posa(0.7) }
        case "scelte": poi(0.6) { m.vai(.scelte) }
        case "meta": poi(0.6) { m.vai(.scanner) }
        case "scheda": poi(1) { m.scheda = .piatto("caponata") }
        case "prodotto": poi(1) { m.scheda = .prodotto(m.dati.prodotti[1]) }
        case "guida": poi(1) { m.scheda = .guida(.cucina) }
        case "assistente": poi(1) { m.scheda = .assistente }
        case "domanda": poi(0.6) { Task { let r = await AssistenteCucina(modello: m).rispondi("Cosa cucino stasera?"); m.avvisi.mostra(r) } }
        case "forma": poi(1) { m.scheda = .ricetta(m.dati.libro[0], nuova: false) }
        case "limone": poi(2) { m.lancia(da: CGRect(x: 280, y: 420, width: 40, height: 20)) }
        case "visore": poi(1) { if let f = m.dati.fotoFrigo.flatMap({ Fototeca.piena($0) }) { m.visore = FotoAperta(immagine: Frigo.conEtichette(f, m.dati.etichette), titolo: "Frigo", da: .zero) } }
        case "camera": m.camera = .frigo
        default: break
        }
    }
    #endif
}

extension Cambusa {
    func vai(_ p: Parte) {
        guard p != parte else { return }
        withAnimation(.spring(duration: 0.38, bounce: 0.02)) { parte = p }
    }
}

/// L'app: fascia di maiolica, testata, sezioni che scorrono, barra in basso.
struct Interno: View {
    let modello: Cambusa

    var body: some View {
        @Bindable var m = modello
        GeometryReader { g in
            VStack(spacing: 0) {
                Fascia(scorri: m.scorri).frame(height: 18)
                    .background(alignment: .top) { Color.cobalto.frame(height: 200).offset(y: -200) }
                testata
                ScrollView(.horizontal) {
                    HStack(spacing: 0) {
                        ForEach(Parte.allCases) { p in
                            sezione(p).containerRelativeFrame(.horizontal).clipped().id(p)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $m.parte)
                .scrollIndicators(.hidden)
                .scrollDisabled(m.penna.attiva)
                .scrollBounceBehavior(.always, axes: .horizontal)
                .onScrollGeometryChange(for: CGFloat.self) { x in x.contentOffset.x / max(1, x.containerSize.width) } action: { _, p in m.scorri.p = p }
                BarraCucina(modello: m, giu: g.safeAreaInsets.bottom)
            }
            .overlay(alignment: .bottom) { VistaAvviso(avvisi: m.avvisi).padding(.bottom, 80 + g.safeAreaInsets.bottom * 0.4) }
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .onChange(of: m.parte) { _, p in
            if p != nil { Tocco.lieve() }
        }
    }

    @ViewBuilder
    private func sezione(_ p: Parte) -> some View {
        switch p {
        case .cucina: VistaCucina(modello: modello)
        case .scanner: VistaScanner(modello: modello)
        case .spesa: VistaSpesa(modello: modello)
        case .libro: VistaLibro(modello: modello, attivo: modello.parte == .libro).background { Trama(nome: "limoni") }
        case .scelte: VistaScelte(modello: modello)
        }
    }

    private var testata: some View {
        let m = modello, p = m.parte ?? .cucina, lungo = p == .libro || p == .scelte
        return HStack(spacing: p == .libro ? 9 : 12) {
            Text(p.titolo).font(Lettera.titolo(lungo ? 25 : 38)).foregroundStyle(Color.cobalto).lineLimit(2).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                .id(p).transition(.opacity)
                .accessibilityAddTraits(.isHeader)
            Button { m.scheda = .guida(p) } label: { EtichettaGuida(solaIcona: p == .libro) }.buttonStyle(Premi()).accessibilityLabel("Guida")
            if p == .libro {
                if m.penna.attiva {
                    Button("Fine") { withAnimation(.easeOut(duration: 0.26)) { m.penna.chiudi() } }
                        .font(Lettera.forte(14)).foregroundStyle(Color.cobalto).padding(.horizontal, 14).frame(height: 36).overlay(Capsule().strokeBorder(Color.cobalto, lineWidth: 1.4)).buttonStyle(Premi())
                } else {
                    Button { m.scheda = .ricetta(Ricetta(nome: ""), nuova: true) } label: {
                        Icona(Dis.piu, 20, 2).foregroundStyle(Color.cobalto).frame(width: 36, height: 36).overlay(Circle().strokeBorder(Color.cobalto, lineWidth: 1.6)).contentShape(Rectangle().inset(by: -5))
                    }
                    .buttonStyle(Premi(scala: 0.9)).accessibilityLabel("Aggiungi una ricetta")
                }
            }
            Button { m.intro = true } label: { PiattoTesta(modello: m) }.buttonStyle(Premi(scala: 0.94)).accessibilityLabel("Rivedi la presentazione")
        }
        .animation(.easeOut(duration: 0.24), value: p)
        .padding(EdgeInsets(top: 10, leading: 18, bottom: 6, trailing: 18))
    }
}

/// Il piatto accanto al titolo: gira mentre si cambia sezione, e fa un giro intero a spesa finita.
struct PiattoTesta: View {
    let modello: Cambusa
    @State private var giro = 0.0

    var body: some View {
        Image(uiImage: Immagini.prendi("piatto-fermo")).resizable().frame(width: 54, height: 54)
            .rotationEffect(.degrees(Double(modello.scorri.p) * 120 + giro))
            .shadow(color: Color.cobalto.opacity(0.3), radius: 3)
            .opacity(modello.intro ? 0 : 1)
            .riquadro { modello.piattoTesta = $0 }
            .onChange(of: modello.giostra) { _, _ in withAnimation(.timingCurve(0.3, 0.6, 0.2, 1, duration: 1.2)) { giro += 360 } }
    }
}

struct Fascia: View {
    let scorri: Scorrimento
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                Color.cobalto
                Image(uiImage: Immagini.prendi("trama-fascia", "png", scala: 3)).resizable(resizingMode: .tile).frame(width: g.size.width + 252, height: 18)
                    .offset(x: -36 - max(-0.8, min(4.8, scorri.p)) * 42)
            }
            .frame(width: g.size.width, height: 18, alignment: .leading).clipped()
        }
        .accessibilityHidden(true)
    }
}

struct BarraCucina: View {
    let modello: Cambusa
    let giu: CGFloat

    var body: some View {
        let m = modello
        ZStack {
            HStack(spacing: 2) {
                HStack(spacing: 2) {
                    ForEach(Parte.allCases) { p in
                        let si = m.parte == p
                        Button { m.vai(p) } label: {
                            VStack(spacing: 3) {
                                IconaParte(parte: p, scelta: si)
                                    .scaleEffect(si ? 1.08 : 1).offset(y: si ? -1 : 0)
                                    .animation(.spring(duration: 0.25, bounce: 0.35), value: si)
                                    .overlay(alignment: .topTrailing) { if p == .spesa { Bollino(modello: m) } }
                                    .riquadro { if p == .spesa { m.iconaSpesa = $0 } }
                                Text(p.breve).font(Lettera.forte(9.8)).lineLimit(1).minimumScaleFactor(0.75)
                            }
                            .frame(maxWidth: .infinity, minHeight: 50).opacity(si ? 1 : 0.5).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(p.breve)
                        .accessibilityAddTraits(si ? .isSelected : [])
                    }
                }
                .overlay(alignment: .topLeading) { Indicatore(scorri: m.scorri).offset(y: -5) }
                Button { m.scheda = .assistente } label: {
                    Icona(Dis.microfono, 20).foregroundStyle(Color.ocra).frame(width: 44, height: 44).overlay(Circle().strokeBorder(Color.ocra, lineWidth: 1.8))
                }
                .buttonStyle(Premi(scala: 0.92)).accessibilityLabel("Assistente").padding(.leading, 4)
            }
            .foregroundStyle(Color.cobalto)
            .opacity(m.penna.attiva ? 0 : 1)
            if m.penna.attiva {
                BarraPenna(penna: m.penna, tinta: .cobalto, rosso: .corallo, tastiera: {
                    guard let (i, _) = m.ricetta(m.pagina) else { return }
                    m.penna.chiudi()
                    m.scheda = .ricetta(m.dati.libro[i], nuova: false)
                }, elimina: { if let (i, _) = m.ricetta(m.pagina) { m.cancella(m.dati.libro[i]) } })
                .frame(maxWidth: .infinity, maxHeight: .infinity).background(.white).transition(.move(edge: .bottom))
            }
        }
        .frame(height: 52)
        .padding(EdgeInsets(top: 5, leading: 7, bottom: max(12, giu - 8), trailing: 7))
        .background(.white)
        .overlay(alignment: .top) { Color.velo.frame(height: 1) }
        .clipped()
        .animation(.spring(duration: 0.26, bounce: 0.05), value: m.penna.attiva)
    }
}

struct Indicatore: View {
    let scorri: Scorrimento
    var body: some View {
        GeometryReader { g in
            let w = (g.size.width - 8) / 5
            UnevenRoundedRectangle(bottomLeadingRadius: 4, bottomTrailingRadius: 4).fill(Color.limone).frame(width: 34, height: 3)
                .offset(x: max(0, min(4, scorri.p)) * (w + 2) + w / 2 - 17)
        }
        .frame(height: 3).allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct Bollino: View {
    let modello: Cambusa
    var body: some View {
        let n = modello.daPrendere
        if n > 0 {
            Text("\(n)").font(.custom("Figtree-Bold", fixedSize: 10.5)).foregroundStyle(Color.notte).padding(.horizontal, 4).frame(minWidth: 17, minHeight: 17)
                .background(Color.limone, in: Capsule())
                .keyframeAnimator(initialValue: 1.0, trigger: modello.salto) { v, s in v.scaleEffect(s) } keyframes: { _ in
                    CubicKeyframe(1.5, duration: 0.15)
                    CubicKeyframe(0.9, duration: 0.14)
                    CubicKeyframe(1, duration: 0.13)
                }
                .offset(x: 9, y: -5)
                .accessibilityLabel("\(n) da prendere")
        }
    }
}

/// Le icone delle sezioni: ognuna ha il suo piccolo movimento quando la si sceglie.
struct IconaParte: View {
    let parte: Parte
    let scelta: Bool
    private let tratto = StrokeStyle(lineWidth: 1.63, lineCap: .round, lineJoin: .round)
    private struct Posa { var y: CGFloat = 0; var o = 1.0; var g = 0.0; var x: CGFloat = 1 }

    var body: some View {
        Group {
            switch parte {
            case .cucina:
                ZStack {
                    Segno("M5 11h14v5a4 4 0 0 1-4 4H9a4 4 0 0 1-4-4zM3 11h18").stroke(style: tratto)
                    vapore("M9 7c0-1.5 1.5-1.5 1.5-3", 0)
                    vapore("M13.5 7c0-1.5 1.5-1.5 1.5-3", 0.14)
                }
            case .scanner:
                ZStack {
                    Segno("M4 7V5h3M20 7V5h-3M4 17v2h3M20 17v2h-3M8 8v8M11 8v8M14 8v8M17 8v8").stroke(style: tratto)
                    Segno("M5 12h14").stroke(Color.corallo, style: tratto)
                        .keyframeAnimator(initialValue: Posa(o: 0), trigger: scelta) { v, p in v.offset(y: p.y).opacity(scelta ? p.o : 0) } keyframes: { _ in
                            KeyframeTrack(\.y) { MoveKeyframe(-5); CubicKeyframe(5, duration: 0.85) }
                            KeyframeTrack(\.o) { LinearKeyframe(1, duration: 0.13); LinearKeyframe(1, duration: 0.59); LinearKeyframe(0, duration: 0.13) }
                        }
                }
            case .spesa:
                Segno("M4 9h16l-1.5 10h-13zM8 9l3-5M16 9l-3-5").stroke(style: tratto)
                    .keyframeAnimator(initialValue: Posa(), trigger: scelta) { v, p in v.rotationEffect(.degrees(scelta ? p.g : 0), anchor: .bottom) } keyframes: { _ in
                        KeyframeTrack(\.g) { CubicKeyframe(-9, duration: 0.15); CubicKeyframe(7, duration: 0.18); CubicKeyframe(-3, duration: 0.15); CubicKeyframe(0, duration: 0.12) }
                    }
            case .libro:
                ZStack {
                    Segno("M12 6.5C10 5 7 4.5 3.5 4.8v13.2c3.5-.3 6.5.2 8.5 1.7 2-1.5 5-2 8.5-1.7V4.8C17 4.5 14 5 12 6.5zM12 6.5v13.2").stroke(style: tratto)
                    Segno("M12 6.5c2-1.5 4.5-2 7.500-1.8v12.3c-3-.2-5.500.4-7.500 1.900z").stroke(style: tratto)
                        .keyframeAnimator(initialValue: Posa(o: 0), trigger: scelta) { v, p in v.scaleEffect(x: p.x).opacity(scelta ? p.o : 0) } keyframes: { _ in
                            KeyframeTrack(\.x) { MoveKeyframe(1); CubicKeyframe(-1, duration: 0.8) }
                            KeyframeTrack(\.o) { MoveKeyframe(1); LinearKeyframe(1, duration: 0.8); MoveKeyframe(0) }
                        }
                }
            case .scelte:
                ZStack {
                    Segno(Dis.regolaLinee).stroke(style: tratto)
                    pomello(Segno.cerchio(16, 7, 2), -5)
                    pomello(Segno.cerchio(10, 12, 2), 5)
                    pomello(Segno.cerchio(18, 17, 2), -5)
                }
            }
        }
        .frame(width: 23, height: 23)
    }

    private func vapore(_ d: String, _ dopo: Double) -> some View {
        Segno(d).stroke(style: tratto)
            .keyframeAnimator(initialValue: Posa(), trigger: scelta) { v, p in v.offset(y: scelta ? p.y : 0).opacity(scelta ? p.o : 1) } keyframes: { _ in
                KeyframeTrack(\.y) { MoveKeyframe(5); LinearKeyframe(5, duration: dopo + 0.001); CubicKeyframe(-1, duration: 0.5); CubicKeyframe(-3, duration: 0.27); CubicKeyframe(0, duration: 0.33) }
                KeyframeTrack(\.o) { MoveKeyframe(0); LinearKeyframe(0, duration: dopo + 0.001); LinearKeyframe(1, duration: 0.5); LinearKeyframe(0.35, duration: 0.27); LinearKeyframe(1, duration: 0.33) }
            }
    }

    private func pomello(_ d: String, _ da: CGFloat) -> some View {
        Segno(d).stroke(style: tratto).background { Segno(d).fill(.white) }
            .keyframeAnimator(initialValue: CGFloat(0), trigger: scelta) { v, x in v.offset(x: scelta ? x : 0) } keyframes: { _ in
                MoveKeyframe(da)
                SpringKeyframe(0, duration: 0.5, spring: Spring(duration: 0.4, bounce: 0.3))
            }
    }
}

struct SchedeCucina: View {
    let modello: Cambusa

    var body: some View {
        let m = modello
        OspiteScheda(scheda: m.scheda, chiudi: { m.scheda = nil }) { s in
            switch s {
            case .piatto(let n): SchedaPiatto(modello: m, nome: n)
            case .prodotto(let p): SchedaProdotto(modello: m, prodotto: p)
            case .ricetta(let r, let n): FormRicetta(modello: m, ricetta: r, nuova: n)
            case .guida(let p): SchedaGuida(parte: p)
            case .assistente:
                let a = AssistenteCucina(modello: m)
                Assistente(ciao: Giorno.saluto + ", " + m.dati.scelte.nome + ". Cosa prepariamo?",
                           esempi: ["Cosa cucino stasera?", "Come si fa la carbonara?", "Cosa manca per la caponata?", "Aggiungi latte alla spesa"],
                           guida: Guida.assistente, conVoce: m.dati.scelte.voce) { await a.rispondi($0) }
            }
        }
    }
}
