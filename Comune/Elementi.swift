import Observation
import SwiftUI

/// Colori e caratteri che cambiano fra le due app: il resto è lo stesso.
struct Tema {
    var tinta: Color
    var inchiostro: Color
    var fondo: Color
    var rigo: Color
    var grigio: Color
    var allarme: Color
    var onda: Color
    var avviso: Color
    var annulla: Color
    var raggioTasto: CGFloat
    var fascia: Color?
    var titolo: Font
    var titoloMaiuscolo: Bool
    var testo: (CGFloat) -> Font
    var medio: (CGFloat) -> Font
    var forte: (CGFloat) -> Font
}

private struct ChiaveTema: EnvironmentKey {
    static let defaultValue = Tema(tinta: .blue, inchiostro: .black, fondo: .white, rigo: .gray, grigio: .gray, allarme: .red, onda: .red, avviso: .black, annulla: .yellow,
                                   raggioTasto: 12, fascia: nil, titolo: .title, titoloMaiuscolo: false, testo: { .system(size: $0) },
                                   medio: { .system(size: $0, weight: .medium) }, forte: { .system(size: $0, weight: .semibold) })
}

extension EnvironmentValues {
    var tema: Tema {
        get { self[ChiaveTema.self] }
        set { self[ChiaveTema.self] = newValue }
    }
}

// MARK: - Tasti e campi

struct Tasto: ButtonStyle {
    var colore: Color?
    var pieno = false
    var stretto = false
    @Environment(\.tema) private var tema
    @Environment(\.isEnabled) private var acceso

    func makeBody(configuration c: Configuration) -> some View {
        let k = colore ?? tema.tinta
        c.label
            .font(tema.forte(stretto ? 14 : 15))
            .foregroundStyle(k)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, stretto ? 7 : 11)
            .padding(.horizontal, stretto ? 14 : 16)
            .frame(maxWidth: pieno ? .infinity : nil)
            .overlay(RoundedRectangle(cornerRadius: min(tema.raggioTasto, 24), style: .continuous).strokeBorder(k, lineWidth: 1.6))
            .contentShape(Rectangle())
            .opacity(acceso ? 1 : 0.55)
            .scaleEffect(c.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.14), value: c.isPressed)
    }
}

struct Campo<C: View>: View {
    let nome: String
    @ViewBuilder let dentro: () -> C
    @Environment(\.tema) private var tema

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(nome).font(tema.forte(12)).tracking(0.5).foregroundStyle(tema.grigio)
            dentro()
                .font(tema.testo(16))
                .foregroundStyle(tema.inchiostro)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(tema.rigo, lineWidth: 1.3))
        }
    }
}

/// L'interruttore con il solo contorno, come nel disegno.
struct Interruttore: View {
    let nome: String
    @Binding var su: Bool
    @Environment(\.tema) private var tema

    var body: some View {
        Button {
            su.toggle()
            Tocco.lieve()
        } label: {
            Capsule().strokeBorder(su ? tema.tinta : Color(hex: 0xB4BACE), lineWidth: 1.6)
                .frame(width: 50, height: 30)
                .overlay(alignment: .leading) {
                    Circle().fill(su ? tema.tinta : Color(hex: 0xB4BACE)).frame(width: 21, height: 21).offset(x: su ? 24.5 : 4.5)
                }
                .animation(.spring(duration: 0.26, bounce: 0.3), value: su)
                .contentShape(Rectangle().inset(by: -8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nome)
        .accessibilityValue(su ? "acceso" : "spento")
        .accessibilityAddTraits(.isToggle)
    }
}

// MARK: - Scheda dal basso

@MainActor
enum Schermo {
    /// Lo spazio in basso della barretta di casa (0 sui telefoni col tasto).
    /// Si misura una volta dalla radice: chiederlo alla finestra mentre SwiftUI disegna blocca l'aggiornamento della vista (le schede non salivano più).
    private(set) static var sotto: CGFloat = 0

    /// Da mettere sulla radice. Con la tastiera aperta il valore è molto più alto e non si prende.
    struct Misura: ViewModifier {
        func body(content: Content) -> some View {
            content.background { Color.clear.onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { if $0 < 60 { Schermo.sotto = $0 } } }
        }
    }
}

/// La scheda che sale dal basso. Si chiude toccando fuori o trascinandola giù.
struct OspiteScheda<T: Identifiable, C: View>: View {
    let scheda: T?
    let chiudi: () -> Void
    @ViewBuilder let contenuto: (T) -> C

    var body: some View {
        GeometryReader { g in
            // con la tastiera aperta il fondo è la tastiera, non il bordo del telefono
            let tastiera = g.safeAreaInsets.bottom > Schermo.sotto + 60, sotto = tastiera ? 0 : Schermo.sotto
            ZStack(alignment: .bottom) {
                Color.clear
                if scheda != nil {
                    Color(hex: 0x0A0E1E, 0.38)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture(perform: chiudi)
                        .accessibilityLabel("Chiudi")
                        .accessibilityAddTraits(.isButton)
                        .transition(.opacity)
                }
                if let s = scheda {
                    Pannello(massima: (g.size.height + sotto) * (tastiera ? 0.98 : 0.88), sotto: sotto, tastiera: tastiera, chiudi: chiudi) { contenuto(s) }
                        .id(s.id)
                        .transition(.move(edge: .bottom))
                }
            }
            .ignoresSafeArea(.container, edges: .bottom)
            .animation(.spring(duration: 0.36, bounce: 0.06), value: scheda?.id)
        }
        .allowsHitTesting(scheda != nil)
    }
}

private struct Pannello<C: View>: View {
    let massima: CGFloat
    let sotto: CGFloat
    let tastiera: Bool
    let chiudi: () -> Void
    @ViewBuilder let contenuto: () -> C
    @Environment(\.tema) private var tema
    @State private var giu: CGFloat = 0
    @State private var alta: CGFloat = 300

    var body: some View {
        let spazio = massima - 28 - sotto
        VStack(spacing: 0) {
            if let f = tema.fascia { f.frame(height: 6) }
            Capsule().fill(tema.inchiostro.opacity(0.22)).frame(width: 40, height: 4).frame(maxWidth: .infinity, minHeight: 22)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { contenuto() }
                    .frame(maxWidth: 640, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.top, 2)
                    .padding(.bottom, 20)
                    .frame(maxWidth: .infinity)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { alta = $0 }
            }
            .scrollDisabled(alta <= spazio)
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .frame(height: max(40, min(alta, spazio)))
            Color.clear.frame(height: sotto)
        }
        .overlay(alignment: .bottomTrailing) {
            // la scheda è più lunga dello spazio sopra la tastiera: un tasto la abbassa
            if tastiera, alta > spazio {
                Button("Fine") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
                    .font(tema.forte(15)).foregroundStyle(tema.tinta).padding(.horizontal, 16).frame(height: 38)
                    .background(tema.fondo, in: Capsule()).overlay(Capsule().strokeBorder(tema.tinta, lineWidth: 1.6))
                    .buttonStyle(Premi()).padding(12)
            }
        }
        .foregroundStyle(tema.inchiostro)
        .background(tema.fondo)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22, style: .continuous))
        // la tastiera di iOS 26 ha gli angoli tondi: dietro deve continuare la scheda
        .background(alignment: .bottom) { if tastiera { tema.fondo.frame(height: 90).offset(y: 88) } }
        .offset(y: max(0, giu))
        .gesture(trascina)
    }

    private var trascina: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { giu = $0.translation.height }
            .onEnded { v in
                if v.translation.height > 110 || (v.velocity.height > 600 && v.translation.height > 20) { chiudi() } else {
                    withAnimation(.spring(duration: 0.3, bounce: 0.1)) { giu = 0 }
                }
            }
    }
}

struct TitoloScheda: View {
    let testo: String
    init(_ t: String) { testo = t }
    @Environment(\.tema) private var tema

    var body: some View {
        Text(tema.titoloMaiuscolo ? testo.uppercased() : testo)
            .font(tema.titolo)
            .foregroundStyle(tema.tinta)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 10)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Avviso con Annulla

@MainActor
@Observable
final class Avvisi {
    struct Voce: Identifiable { let id = UUID(); let testo: String; let annulla: (() -> Void)? }
    private(set) var ora: Voce?
    @ObservationIgnored private var via: Task<Void, Never>?

    func mostra(_ t: String, annulla: (() -> Void)? = nil) {
        via?.cancel()
        withAnimation(.easeOut(duration: 0.25)) { ora = Voce(testo: t, annulla: annulla) }
        via = Task {
            try? await Task.sleep(for: .seconds(4.5))
            guard !Task.isCancelled else { return }
            togli()
        }
    }

    func togli() {
        via?.cancel()
        withAnimation(.easeOut(duration: 0.25)) { ora = nil }
    }
}

struct VistaAvviso: View {
    let avvisi: Avvisi
    @Environment(\.tema) private var tema

    var body: some View {
        if let v = avvisi.ora {
            HStack(spacing: 12) {
                Text(v.testo).font(tema.medio(14.5)).foregroundStyle(.white).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                if let a = v.annulla {
                    Button("Annulla") {
                        avvisi.togli()
                        a()
                    }
                    .font(tema.forte(14.5))
                    .foregroundStyle(tema.annulla)
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(tema.avviso, in: RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal, 14)
            .transition(.offset(y: 20).combined(with: .opacity))
            .id(v.id)
        }
    }
}

// MARK: - Assistente

struct Onda: View {
    var attiva: Bool
    var livello: CGFloat
    private static let fasi: [Double] = [0, 0.9, 2.2, 0.4, 1.7]

    var body: some View {
        TimelineView(.animation(paused: !attiva)) { t in
            let ora = t.date.timeIntervalSinceReferenceDate
            HStack(spacing: 4) {
                ForEach(0..<5, id: \.self) { i in
                    let o = (sin(ora * 8 + Self.fasi[i]) + 1) / 2
                    RoundedRectangle(cornerRadius: 2).frame(width: 4, height: attiva ? 6 + 18 * (0.25 + 0.75 * livello) * o : 6)
                }
            }
            .frame(height: 26)
        }
    }
}

/// L'assistente: ascolta appena si apre, risponde a voce, si può anche scrivere.
struct Assistente: View {
    let ciao: String
    let esempi: [String]
    var guida: String?
    var conVoce: Bool
    let rispondi: (String) async -> String

    @Environment(\.tema) private var tema
    @State private var frase = ""
    @State private var scritto = ""
    @State private var pensa = false
    @State private var ascolto = Ascolto()
    /// Finché la scheda è aperta: dopo, le risposte in arrivo non devono più parlare né riaprire il microfono.
    @State private var viva = false
    @State private var domanda = 0
    @FocusState private var scrive: Bool
    @Environment(\.scenePhase) private var fase

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                TitoloScheda("Assistente")
                Spacer()
                if let guida {
                    Button {
                        Voce.comune.zitta()
                        ascolto.ferma()
                        frase = guida
                    } label: { EtichettaGuida() }
                        .buttonStyle(Premi())
                        .padding(.bottom, 10)
                }
            }
            Button { ascolto.attivo ? ascolto.concludi() : ascolta() } label: {
                HStack(spacing: 12) {
                    Onda(attiva: ascolto.attivo || pensa || Voce.comune.parla, livello: ascolto.attivo ? ascolto.livello : 0.7)
                    if !ascolto.attivo, !Voce.comune.parla, !pensa { Icona(Dis.microfono, 22, 1.7).transition(.opacity) }
                }
                .foregroundStyle(tema.onda)
                .frame(minWidth: 60, minHeight: 34, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(ascolto.attivo ? "Ho finito di parlare" : "Parla")
            .padding(.bottom, 6)
            Text(ascolto.attivo && !ascolto.testo.isEmpty ? ascolto.testo : frase)
                .font(tema.testo(16.5))
                .lineSpacing(3.5)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .topLeading)
                .padding(.bottom, 12)
            Righe(spazio: 7) {
                ForEach(esempi, id: \.self) { e in
                    Button(e) { chiedi(e, aVoce: false) }
                        .buttonStyle(Pillola())
                }
            }
            .padding(.bottom, 14)
            HStack(spacing: 8) {
                TextField("Scrivi", text: $scritto)
                    .font(tema.testo(16))
                    .focused($scrive)
                    .submitLabel(.send)
                    .onSubmit { invia() }
                    .padding(.horizontal, 14)
                    .frame(height: 46)
                    .overlay(RoundedRectangle(cornerRadius: min(23, tema.raggioTasto)).strokeBorder(tema.rigo, lineWidth: 1.3))
                Button("Invia", action: invia).buttonStyle(Tasto())
            }
        }
        .onAppear {
            viva = true
            frase = ciao
            #if DEBUG
            if Prova.attiva { return }
            #endif
            ascolta()
        }
        .onChange(of: scrive) { _, si in if si { ascolto.ferma() } }
        .onChange(of: fase) { _, f in if f == .background { ascolto.ferma() } }
        .onDisappear {
            viva = false
            ascolto.ferma()
            Voce.comune.zitta()
        }
    }

    private func ascolta() {
        // se intanto è partita una telefonata o l'app è stata lasciata, il microfono resta spento
        guard viva, UIApplication.shared.applicationState == .active else { return }
        Voce.comune.zitta()
        Task {
            _ = await ascolto.inizia { t in
                if !t.isEmpty { chiedi(t, aVoce: true) }
            }
        }
    }

    private func invia() {
        let t = scritto.pulita
        guard !t.isEmpty else { return }
        scritto = ""
        scrive = false
        chiedi(t, aVoce: false)
    }

    private func chiedi(_ q: String, aVoce: Bool) {
        ascolto.ferma()
        Voce.comune.zitta()
        domanda += 1
        let questa = domanda
        Task {
            pensa = true
            let r = await rispondi(q)
            guard viva, questa == domanda else { return }
            pensa = false
            withAnimation(.easeOut(duration: 0.2)) { frase = r }
            guard conVoce else { return }
            // dopo una domanda a voce si rimette in ascolto da solo
            Voce.comune.di(r) { if aVoce { ascolta() } }
        }
    }
}

struct EtichettaGuida: View {
    var solaIcona = false
    @Environment(\.tema) private var tema

    var body: some View {
        HStack(spacing: 5) {
            Icona(Dis.guida, 15, 1.9)
            if !solaIcona { Text("Guida").font(tema.forte(12.5)) }
        }
        .foregroundStyle(tema.tinta)
        .padding(.horizontal, 11)
        .frame(height: 31)
        .background(tema.fondo.opacity(0.7), in: Capsule())
        .overlay(Capsule().strokeBorder(tema.tinta, lineWidth: 1.3))
        .contentShape(Rectangle().inset(by: -6))
    }
}

struct Pillola: ButtonStyle {
    var bordo: Color?
    var tinta: Color?
    var fondo: Color = .clear
    @Environment(\.tema) private var tema

    func makeBody(configuration c: Configuration) -> some View {
        c.label
            .font(tema.testo(13.5))
            .foregroundStyle(tinta ?? tema.inchiostro)
            .padding(.horizontal, 13)
            .frame(minHeight: 34)
            .background(fondo, in: Capsule())
            .overlay(Capsule().strokeBorder(bordo ?? tema.inchiostro.opacity(0.8), lineWidth: 1.2))
            .contentShape(Rectangle())
            .scaleEffect(c.isPressed ? 0.93 : 1)
            .animation(.easeOut(duration: 0.14), value: c.isPressed)
    }
}

/// Mette gli elementi in riga e va a capo quando non ci stanno.
struct Righe: Layout {
    var spazio: CGFloat = 7

    private func disponi(_ largo: CGFloat, _ v: Subviews) -> ([CGPoint], CGSize) {
        var x: CGFloat = 0, y: CGFloat = 0, alto: CGFloat = 0, massimo: CGFloat = 0
        var posti: [CGPoint] = []
        for s in v {
            let m = s.sizeThatFits(ProposedViewSize(width: largo, height: nil))
            if x > 0, x + m.width > largo { x = 0; y += alto + spazio; alto = 0 }
            posti.append(CGPoint(x: x, y: y))
            x += m.width + spazio
            massimo = max(massimo, x - spazio)
            alto = max(alto, m.height)
        }
        return (posti, CGSize(width: massimo, height: y + alto))
    }

    func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (_, m) = disponi(p.width ?? .infinity, subviews)
        return CGSize(width: p.width ?? m.width, height: m.height)
    }

    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (posti, _) = disponi(b.width, subviews)
        for (i, s) in subviews.enumerated() {
            s.place(at: CGPoint(x: b.minX + posti[i].x, y: b.minY + posti[i].y), proposal: ProposedViewSize(width: b.width, height: nil))
        }
    }
}

/// Foglio di sistema per mandare un testo, una foto o un PDF.
struct Condividi: UIViewControllerRepresentable {
    let cose: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: cose, applicationActivities: nil) }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
}

struct DaCondividere: Identifiable { let id = UUID(); let cose: [Any] }

struct PaginaWeb: Identifiable { let id = UUID(); let url: URL }

/// Il riquadro di un elemento, in coordinate dello schermo.
extension View {
    func riquadro(_ f: @escaping (CGRect) -> Void) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { f($0) }
    }
}

#if DEBUG
/// Prove nel simulatore: con «-prova nome» l'app si apre su una schermata precisa, con dati di esempio.
enum Prova {
    static let nome: String? = {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-prova"), i + 1 < a.count else { return nil }
        return a[i + 1]
    }()
    static var attiva: Bool { nome != nil }
    static func nota(_ s: String) { NSLog("PROVA %@", s) }

    /// Nelle prove col dito («-sentinella»): segna ogni volta che lo schermo resta fermo.
    static func sentinella() {
        guard ProcessInfo.processInfo.arguments.contains("-sentinella") else { return }
        Thread.detachNewThread {
            while true {
                let da = DispatchTime.now(), risposta = DispatchSemaphore(value: 0)
                DispatchQueue.main.async { risposta.signal() }
                if risposta.wait(timeout: .now() + 0.4) == .timedOut {
                    nota("BLOCCO")
                    risposta.wait()
                }
                let ms = Int((DispatchTime.now().uptimeNanoseconds - da.uptimeNanoseconds) / 1_000_000)
                if ms > 100 { nota("fermo per \(ms) ms") }
                Thread.sleep(forTimeInterval: 0.02)
            }
        }
    }
}
#endif
