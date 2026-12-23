import SwiftUI
import UserNotifications

@main
struct AgendaApp: App {
    @UIApplicationDelegateAdaptor(Portiere.self) private var portiere

    var body: some Scene {
        WindowGroup {
            Radice().preferredColorScheme(.light)
        }
    }
}

/// Mostra i promemoria anche ad agenda aperta.
final class Portiere: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}

struct Radice: View {
    @State private var modello = Modello()
    @State private var serratura = Serratura()
    @State private var via: Date?
    @Environment(\.scenePhase) private var fase

    var body: some View {
        let m = modello
        ZStack {
            Color.foglio.ignoresSafeArea()
            Interno(modello: m, serratura: serratura) { chiudi() }
                .ignoresSafeArea(.keyboard)
                .accessibilityHidden(!m.aperta)
            if !m.aperta {
                VistaCopertina(modello: m, serratura: serratura).zIndex(2)
            }
            if m.camera != nil || m.mostrata != nil {
                VistaCamera(modello: m, inizio: m.camera, salvata: m.mostrata).transition(.opacity).zIndex(3)
            }
            SchedeAgenda(modello: m, serratura: serratura, scheda: m.scheda).zIndex(4)
            #if DEBUG
            Spia(modello: m, nome: "radice").zIndex(9)
            SpiaDue(modello: m, serratura: serratura, nome: "radice-due").zIndex(8)
            #endif
            if let f = m.visore {
                Visore(foto: f) { m.visore = nil }.ignoresSafeArea().zIndex(5)
            }
        }
        .modifier(Schermo.Misura())
        .environment(\.tema, .agenda)
        .statusBarHidden(!m.aperta || m.visore != nil || m.camera != nil || m.mostrata != nil)
        .animation(.easeOut(duration: 0.22), value: m.camera != nil || m.mostrata != nil)
        .onAppear(perform: avvia)
        .onChange(of: fase, initial: true) { _, f in
            switch f {
            case .background:
                via = Date()
                m.salvaSubito()
                Voce.comune.zitta()
            case .active:
                if let v = via, m.aperta, Date().timeIntervalSince(v) > 300 { chiudi() }
                via = nil
                if !m.aperta, serratura.stato == .chiusa, m.dati.scelte.volto, !provando { serratura.volto() }
            default: break
            }
        }
    }

    private var provando: Bool {
        #if DEBUG
        Prova.attiva
        #else
        false
        #endif
    }

    private func avvia() {
        #if DEBUG
        if Prova.attiva { prova(); return }
        #endif
        if !modello.dati.scelte.volto { serratura.mostraCodice() }
    }

    /// Un tocco sul logo richiude l'agenda.
    private func chiudi() {
        modello.penna.chiudi()
        modello.scheda = nil
        modello.camera = nil
        modello.mostrata = nil
        serratura.richiudi()
        modello.aperta = false
        if modello.dati.scelte.volto {
            Task {
                try? await Task.sleep(for: .milliseconds(700))
                if !modello.aperta { serratura.volto() }
            }
        } else { serratura.mostraCodice() }
    }

    #if DEBUG
    private func prova() {
        let m = modello, n = (Prova.nome ?? "").components(separatedBy: "-").first ?? ""
        if n == "copertina" { return }
        serratura.apri()
        if n == "sbloccata" { return }
        m.aperta = true
        func poi(_ s: Double, _ f: @escaping @MainActor () -> Void) { Task { try? await Task.sleep(for: .seconds(s)); Prova.nota("prima"); f(); Prova.nota("dopo \(ObjectIdentifier(m)) \(m.scheda?.id ?? "-")") } }
        switch n {
        case "sfoglio": poi(1.5) { m.libroGiorni.posa(0.36) }
        case "sfoglio2": poi(1.5) { m.libroGiorni.posa(0.68) }
        case "indietro": poi(1.5) { m.libroGiorni.posa(0.55, verso: -1) }
        case "gira": poi(1.5) { m.vai(a: Giorno.piu(m.giorno, 1)) }
        case "impegno": poi(1) { m.scheda = .impegno(m.dati.impegni[1], nuovo: false) }
        case "appunti": m.sezione = .appunti
        case "nota": m.nota = Modello.chiave(m.dati.appunti[1]); m.sezione = .appunti
        case "mano": m.nota = Modello.chiave(m.dati.appunti[0]); m.sezione = .appunti
        case "penna": m.nota = Modello.chiave(m.dati.appunti[0]); m.sezione = .appunti; poi(1.2) { m.richiesta = .penna }
        case "evidenzia": m.nota = Modello.chiave(m.dati.appunti[0]); m.sezione = .appunti; poi(1.2) { m.richiesta = .penna }; poi(2.2) { m.penna.scegli(.evidenzia) }
        case "condividi": m.nota = Modello.chiave(m.dati.appunti[1]); m.sezione = .appunti
            // si vede proprio l'immagine che verrebbe mandata
            poi(2) { if let i = m.daMandare(scala: 3)?.first as? UIImage { m.visore = FotoAperta(immagine: i, titolo: "Condividi", da: .zero) } }
        case "tastiera": m.nota = Modello.chiave(m.dati.appunti[2]); m.sezione = .appunti; poi(1.2) { m.richiesta = .tastiera }
        case "rubrica": m.lettera = "2.0"; m.sezione = .rubrica
        case "persona": m.sezione = .rubrica; poi(1) { m.scheda = .persona(m.dati.rubrica[4]) }
        case "foto": m.sezione = .foto
        case "impostazioni": m.sezione = .impostazioni
        case "assistente": poi(1) { m.scheda = .assistente }
        case "domanda": poi(0.5) { Task { let r = await AssistenteAgenda(modello: m).rispondi("Cosa ho oggi?"); m.avvisi.mostra(r) } }
        case "codice": poi(1) { m.scheda = .nuovoCodice }
        case "camera": m.camera = .scansiona
        case "scansione": m.mostrata = m.dati.foto[0]
        case "oggetto": m.mostrata = m.dati.foto[1]
        case "testo": m.mostrata = m.dati.foto[2]
        case "traduzione": m.mostrata = m.dati.foto[3]
        case "visore": poi(1) { m.ingrandisci(m.dati.foto[1]) }
        default: break
        }
    }
    #endif
}

/// L'agenda aperta: testata, sezione, barra in basso.
struct Interno: View {
    let modello: Modello
    let serratura: Serratura
    let chiudi: () -> Void
    @State private var detta = Ascolto()
    @State private var primaDetta = ""
    @State private var manda: DaCondividere?
    @Environment(\.displayScale) private var scala

    var body: some View {
        let m = modello
        GeometryReader { g in
            VStack(spacing: 0) {
                testata
                Group {
                    switch m.sezione {
                    case .agenda: VistaGiorni(modello: m)
                    case .appunti: VistaAppunti(modello: m)
                    case .rubrica: VistaRubrica(modello: m)
                    case .foto: VistaFoto(modello: m)
                    case .impostazioni: VistaImpostazioni(modello: m, serratura: serratura)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.opacity)
                .animation(.easeOut(duration: 0.22), value: m.sezione)
                .zIndex(1)
                barra(g.safeAreaInsets.bottom)
            }
            #if DEBUG
            .background { Spia(modello: m, nome: "interno") }
            #endif
            .overlay(alignment: .bottom) { VistaAvviso(avvisi: m.avvisi).padding(.bottom, 86 + g.safeAreaInsets.bottom * 0.4) }
            .ignoresSafeArea(.container, edges: .bottom)
        }
    }

    private var testata: some View {
        let m = modello
        return HStack(spacing: 11) {
            Button(action: chiudi) {
                Image(uiImage: Immagini.prendi("logo-messina", "png")).resizable().scaledToFit().frame(height: 19)
                    .padding(.vertical, 5).padding(.horizontal, 7)
                    .background(.white, in: RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.rigo, lineWidth: 1))
                    .contentShape(Rectangle().inset(by: -8))
            }
            .buttonStyle(Premi())
            .accessibilityLabel("Chiudi l'agenda")
            VStack(alignment: .leading, spacing: 0) {
                Text(titolo.uppercased()).font(Testo.corsivo(29)).foregroundStyle(Color.blu).lineLimit(1).minimumScaleFactor(0.7).frame(height: 30)
                Text(sotto).font(Testo.normale(12.5)).foregroundStyle(Color.grigio).lineLimit(1)
            }
            .id(m.sezione == .agenda ? m.giorno : m.sezione.rawValue)
            .transition(.opacity)
            .animation(.easeOut(duration: 0.22), value: m.giorno)
            .frame(maxWidth: .infinity, alignment: .leading)
            if m.penna.attiva || m.scrivendo {
                Button("Fine") {
                    if m.scrivendo { m.richiesta = .fine } else { withAnimation(.easeOut(duration: 0.26)) { m.penna.chiudi() } }
                }
                .font(Testo.forte(15)).foregroundStyle(Color.blu).padding(.horizontal, 15).frame(height: 37).overlay(Capsule().strokeBorder(Color.blu, lineWidth: 1.6))
                .buttonStyle(Premi())
            } else if m.sezione != .impostazioni {
                if m.sezione == .appunti, m.appunto(m.nota) != nil {
                    Button { if let c = m.daMandare(scala: scala) { manda = DaCondividere(cose: c) } } label: {
                        Icona(Dis.condividi, 19, 1.8).foregroundStyle(Color.blu).frame(width: 37, height: 37).overlay(Circle().strokeBorder(Color.blu, lineWidth: 1.6)).contentShape(Rectangle().inset(by: -5))
                    }
                    .buttonStyle(Premi(scala: 0.92))
                    .accessibilityLabel("Condividi")
                }
                Button(action: nuovo) {
                    Icona(Dis.piu, 21, 1.9).foregroundStyle(Color.blu).frame(width: 37, height: 37).overlay(Circle().strokeBorder(Color.blu, lineWidth: 1.6)).contentShape(Rectangle().inset(by: -5))
                }
                .buttonStyle(Premi(scala: 0.92))
                .accessibilityLabel("Nuovo")
            }
        }
        .padding(EdgeInsets(top: 7, leading: 14, bottom: 4, trailing: 12))
        .sheet(item: $manda) { Condividi(cose: $0.cose).presentationDetents([.medium, .large]) }
    }

    private var titolo: String { modello.sezione == .agenda ? Giorno.nome(modello.giorno) : modello.sezione.rawValue.maiuscola }

    private var sotto: String {
        let m = modello
        switch m.sezione {
        case .agenda: return Giorno.esteso(m.giorno)
        case .appunti:
            if let (i, _) = m.appunto(m.nota) { return "\(i + 1) di \(m.dati.appunti.count)" }
            return m.dati.appunti.count == 1 ? "1 appunto" : "\(m.dati.appunti.count) appunti"
        case .rubrica: return m.dati.rubrica.count == 1 ? "1 contatto" : "\(m.dati.rubrica.count) contatti"
        case .foto: return "\(m.dati.foto.count) foto"
        case .impostazioni: return "Versione " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
        }
    }

    private func nuovo() {
        let m = modello
        switch m.sezione {
        case .agenda: m.scheda = .impegno(Impegno(giorno: m.giorno, ora: "09:00", titolo: "", avviso: m.dati.scelte.avviso), nuovo: true)
        case .appunti: m.nuovoAppunto()
        case .rubrica: m.scheda = .nuovaPersona
        case .foto: m.camera = .riconosci
        case .impostazioni: break
        }
    }

    private static let voci: [(Sezione, String, String)] = [
        (.agenda, "Agenda", "M5 4h12a2 2 0 0 1 2 2v14H7a2 2 0 0 1-2-2zM9 4v16M12 9h4M12 13h4"),
        (.appunti, "Appunti", Dis.penna),
        (.rubrica, "Rubrica", Segno.cerchio(12, 8, 3.5) + "M5 20c.6-3.6 3.3-5.5 7-5.5s6.4 1.9 7 5.5"),
        (.foto, "Foto", Dis.macchina),
        (.impostazioni, "Impostazioni", Dis.regolaLinee + Segno.cerchio(16, 7, 2) + Segno.cerchio(10, 12, 2) + Segno.cerchio(18, 17, 2))
    ]

    private func barra(_ giu: CGFloat) -> some View {
        let m = modello
        return ZStack {
            HStack(spacing: 2) {
                ForEach(Self.voci, id: \.0) { s, n, d in
                    let si = m.sezione == s
                    Button {
                        guard !si else { return }
                        m.penna.chiudi()
                        m.sezione = s
                        Tocco.lieve()
                    } label: {
                        VStack(spacing: 3) {
                            Icona(d)
                            Text(n).font(Testo.forte(9.8)).lineLimit(1).minimumScaleFactor(0.75)
                        }
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .opacity(si ? 1 : 0.5)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(si ? .isSelected : [])
                }
                Button { m.scheda = .assistente } label: {
                    Icona(Dis.microfono).foregroundStyle(Color.rosso).frame(width: 52, height: 52).overlay(Circle().strokeBorder(Color.rosso, lineWidth: 1.8))
                }
                .buttonStyle(Premi(scala: 0.92))
                .accessibilityLabel("Assistente")
                .padding(.leading, 4)
            }
            .foregroundStyle(Color.blu)
            .opacity(m.penna.attiva ? 0 : 1)
            if m.penna.attiva {
                BarraPenna(penna: m.penna, tinta: .blu, rosso: .rosso, voce: { dettatura() }, detta: detta.attivo, tastiera: { m.richiesta = .tastiera }, elimina: { m.cancellaAppunto() })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.panna)
                    .transition(.move(edge: .bottom))
            }
        }
        .frame(height: 54)
        .padding(EdgeInsets(top: 5, leading: 7, bottom: max(12, giu - 8), trailing: 7))
        .background(Color.panna)
        .overlay(alignment: .top) { Color.rigo.frame(height: 1) }
        .clipped()
        .animation(.spring(duration: 0.26, bounce: 0.05), value: m.penna.attiva)
        .onChange(of: detta.testo) { _, t in scriviDetto(t) }
        .onChange(of: m.nota) { _, _ in detta.ferma() }
    }

    /// Dettatura: le parole compaiono sulla pagina mentre si parla.
    private func dettatura() {
        if detta.attivo { detta.concludi(); return }
        guard let (i, _) = modello.appunto(modello.nota) else { return }
        let t = modello.dati.appunti[i].testo
        primaDetta = t.isEmpty ? "" : t + "\n"
        Task {
            let ok = await detta.inizia(pausa: 3.5, attesa: 8) { _ in modello.libroAppunti.rinfresca() }
            if !ok { modello.avvisi.mostra("Il microfono è spento per questa app.") }
        }
    }

    private func scriviDetto(_ t: String) {
        guard detta.attivo, !t.isEmpty, let (i, _) = modello.appunto(modello.nota) else { return }
        modello.dati.appunti[i].testo = primaDetta + t
    }
}

#if DEBUG
struct Spia: View {
    let modello: Modello
    let nome: String
    var body: some View {
        let _ = Prova.nota("spia \(nome) \(ObjectIdentifier(modello)): \(modello.scheda?.id ?? "nessuna")")
        Color.clear.allowsHitTesting(false)
    }
}
struct SpiaDue: View {
    let modello: Modello
    let serratura: Serratura
    let nome: String
    var body: some View {
        let _ = Prova.nota("spia \(nome) \(ObjectIdentifier(modello)): \(modello.scheda?.id ?? "nessuna")")
        Color.clear.allowsHitTesting(false)
    }
}
#endif

/// Le schede che salgono dal basso.
struct SchedeAgenda: View {
    let modello: Modello
    let serratura: Serratura
    let scheda: SchedaAgenda?

    var body: some View {
        let m = modello
        #if DEBUG
        let _ = Prova.nota("schede: \(scheda?.id ?? "nessuna")")
        #endif
        OspiteScheda(scheda: scheda, chiudi: { m.scheda = nil }) { s in
            switch s {
            case .impegno(let i, let n): SchedaImpegno(modello: m, impegno: i, nuovo: n)
            case .persona(let p): SchedaPersona(modello: m, persona: p)
            case .nuovaPersona: FormPersona(modello: m, persona: Persona(nome: "", ruolo: "", telefono: ""), nuova: true)
            case .modificaPersona(let p): FormPersona(modello: m, persona: p, nuova: false)
            case .assistente:
                let a = AssistenteAgenda(modello: m)
                Assistente(ciao: Giorno.saluto + ", " + m.dati.scelte.nome + ". Mi dica.",
                           esempi: ["Leggi la giornata", "Cosa ho domani?", "Segna giovedì alle 10 il commercialista", "Numero dell'officina", "Che cos'è questo?"],
                           conVoce: m.dati.scelte.voce) { await a.rispondi($0) }
            case .codice:
                Tastierino(uso: .apri) { _ in
                    m.scheda = nil
                    serratura.apri()
                }
            case .nuovoCodice:
                Tastierino(uso: .nuovo) { c in
                    let vecchio = Serratura.codice
                    Portachiavi.scrivi(Serratura.chiaveCodice, c)
                    m.scheda = nil
                    m.avvisi.mostra("Codice cambiato") { Portachiavi.scrivi(Serratura.chiaveCodice, vecchio) }
                }
            }
        }
    }
}

struct SchedaImpegno: View {
    let modello: Modello
    @State var impegno: Impegno
    let nuovo: Bool
    @State private var giorno = Date()
    @State private var ora = Date()
    @FocusState private var scrive: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TitoloScheda(nuovo ? "Nuovo" : "Impegno")
            VStack(spacing: 10) {
                Campo(nome: "Titolo") { TextField("", text: $impegno.titolo).focused($scrive).submitLabel(.done).onSubmit(salva) }
                HStack(spacing: 10) {
                    Campo(nome: "Giorno") { DatePicker("", selection: $giorno, displayedComponents: .date).labelsHidden().datePickerStyle(.compact).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, -6).padding(.leading, -8) }
                    Campo(nome: "Ora") { DatePicker("", selection: $ora, displayedComponents: .hourAndMinute).labelsHidden().datePickerStyle(.compact).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, -6).padding(.leading, -8) }
                }
                Campo(nome: "Avviso") {
                    Menu {
                        ForEach([(10, "10 minuti prima"), (30, "30 minuti prima"), (60, "1 ora prima"), (0, "Nessuno")], id: \.0) { v, t in Button(t) { impegno.avviso = v } }
                    } label: {
                        HStack {
                            Text(impegno.avviso == 0 ? "Nessuno" : impegno.avviso == 60 ? "1 ora prima" : "\(impegno.avviso) minuti prima")
                            Spacer()
                            Icona("M7 10l5 5 5-5", 18, 2).foregroundStyle(Color.grigio)
                        }
                        .contentShape(Rectangle())
                    }
                }
            }
            .environment(\.locale, Locale(identifier: "it_IT"))
            HStack(spacing: 10) {
                Button("Salva", action: salva).buttonStyle(Tasto(pieno: true)).disabled(impegno.titolo.pulita.isEmpty)
                if !nuovo {
                    Button("Elimina") {
                        modello.cancella(impegno)
                        modello.scheda = nil
                    }
                    .buttonStyle(Tasto(colore: .rosso, pieno: true))
                }
            }
            .padding(.top, 14)
        }
        .tint(Color.blu)
        .onAppear {
            giorno = Giorno.data(impegno.giorno)
            ora = Giorno.calendario.date(bySettingHour: impegno.minuti / 60, minute: impegno.minuti % 60, second: 0, of: Date()) ?? Date()
            #if DEBUG
            if Prova.attiva { return }
            #endif
            if nuovo { scrive = true }
        }
    }

    private func salva() {
        guard !impegno.titolo.pulita.isEmpty else { return }
        impegno.titolo = impegno.titolo.pulita
        impegno.giorno = Giorno.chiave(giorno)
        let c = Giorno.calendario.dateComponents([.hour, .minute], from: ora)
        impegno.ora = String(format: "%02d:%02d", c.hour ?? 9, c.minute ?? 0)
        modello.scheda = nil
        modello.segna(impegno)
        Tocco.lieve()
    }
}

struct SchedaPersona: View {
    let modello: Modello
    let persona: Persona

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                TitoloScheda(persona.nome)
                Spacer()
                Button("Modifica") { modello.scheda = .modificaPersona(persona) }.font(Testo.forte(14)).foregroundStyle(Color.blu).buttonStyle(Premi()).padding(.bottom, 8)
            }
            if !persona.ruolo.isEmpty { Text(persona.ruolo).font(Testo.normale(15)).foregroundStyle(Color.grigio).padding(.top, -6).padding(.bottom, 8) }
            Text(persona.telefono).font(Testo.stretto(26)).tracking(0.7).monospacedDigit().padding(.bottom, 14).textSelection(.enabled)
            HStack(spacing: 10) {
                Button("Chiama") {
                    if let u = URL(string: "tel:" + persona.telefono.filter { $0.isNumber || $0 == "+" }) { UIApplication.shared.open(u) }
                }
                .buttonStyle(Tasto(pieno: true))
                Button("Elimina") {
                    let p = persona
                    modello.dati.rubrica.removeAll { $0.id == p.id }
                    modello.scheda = nil
                    modello.avvisi.mostra("Tolto: " + p.nome) { modello.dati.rubrica.append(p) }
                }
                .buttonStyle(Tasto(colore: .rosso, pieno: true))
            }
        }
    }
}

struct FormPersona: View {
    let modello: Modello
    @State var persona: Persona
    let nuova: Bool
    @FocusState private var campo: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TitoloScheda(nuova ? "Nuovo" : "Modifica")
            VStack(spacing: 10) {
                Campo(nome: "Nome") { TextField("", text: $persona.nome).focused($campo, equals: 0).submitLabel(.next).onSubmit { campo = 1 } }
                Campo(nome: "Ruolo") { TextField("", text: $persona.ruolo).focused($campo, equals: 1).submitLabel(.next).onSubmit { campo = 2 } }
                Campo(nome: "Telefono") { TextField("", text: $persona.telefono).keyboardType(.phonePad).textContentType(.telephoneNumber).focused($campo, equals: 2) }
            }
            Button("Salva") {
                var p = persona
                p.nome = p.nome.pulita.maiuscola
                p.ruolo = p.ruolo.pulita
                p.telefono = p.telefono.pulita
                modello.dati.rubrica.removeAll { $0.id == p.id }
                modello.dati.rubrica.append(p)
                modello.scheda = nil
                modello.mostraPersona(p)
                Tocco.lieve()
            }
            .buttonStyle(Tasto(pieno: true))
            .disabled(persona.nome.pulita.isEmpty || persona.telefono.pulita.isEmpty)
            .padding(.top, 14)
        }
        .onAppear { if nuova { campo = 0 } }
    }
}
