import Foundation
import Observation
import PencilKit
import SwiftUI
import UserNotifications

// I dati dell'agenda: restano sul telefono.

struct Impegno: Codable, Identifiable, Hashable {
    var id = UUID()
    var giorno: String
    var ora: String
    var titolo: String
    /// Minuti prima; 0 = nessun avviso
    var avviso: Int

    var minuti: Int { (Int(ora.prefix(2)) ?? 0) * 60 + (Int(ora.suffix(2)) ?? 0) }
}

struct Appunto: Codable, Identifiable, Hashable {
    var id = UUID()
    var titolo = ""
    var testo = ""
    var giorno: String
    var foto: UUID?
    /// Un disegno per pagina
    var inchiostro: [Int: Data] = [:]
    /// Larghezza della pagina su cui è stato scritto
    var largo: Double = 0
}

struct Persona: Codable, Identifiable, Hashable {
    var id = UUID()
    var nome: String
    var ruolo: String
    var telefono: String
}

enum ModoFoto: String, Codable, CaseIterable, Identifiable {
    case riconosci, scansiona, trascrivi, traduci
    var id: String { rawValue }
    var nome: String { rawValue.maiuscola }
    var segno: String {
        switch self {
        case .riconosci: "M4 8V5h3M20 8V5h-3M4 16v3h3" + Segno.cerchio(12, 11.5, 3.7) + "M14.8 14.3l4.7 4.7"
        case .scansiona: "M7 9V3h7l4 4v2M14 3v4h4M7 15v6h11v-6M3 12h18"
        case .trascrivi: "M4 15c1.5-6 4-9 5.3-8s-1.8 7 .2 7 2.2-3.5 4-3.5.6 3.5 2.5 3.5S18.5 12 20 11M4 20h16"
        case .traduci: "M4 6h9M8.5 4v2M6 6c.6 3.2 3 5.5 6 6.5M11 6c-.6 3.2-3 5.6-7 7M12 20l4-9 4 9M13.5 17h5"
        }
    }
}

struct FotoSalvata: Codable, Identifiable, Hashable {
    struct Dato: Codable, Hashable { var nome: String; var valore: String }
    var id = UUID()
    var modo: ModoFoto
    var giorno: String
    var file: String
    /// Solo per Traduci: la foto con sopra il testo in italiano
    var tradotta: String?
    var nome: String
    var dati: [Dato] = []
    var ricerca = ""
    var testo = ""
    var lingua = ""
}

struct Scelte: Codable, Hashable {
    var carta = 0
    var nome = "signor Costa"
    var saluto = true
    var voce = true
    var avviso = 30
    var volto = true
    var vibra = true
}

struct DatiAgenda: Codable {
    var impegni: [Impegno] = []
    var appunti: [Appunto] = []
    var rubrica: [Persona] = []
    var foto: [FotoSalvata] = []
    var scelte = Scelte()
}

enum Sezione: String, CaseIterable, Identifiable {
    case agenda, appunti, rubrica, foto, impostazioni
    var id: String { rawValue }
}

enum SchedaAgenda: Identifiable {
    case impegno(Impegno, nuovo: Bool)
    case persona(Persona)
    case nuovaPersona
    case assistente
    case codice
    case nuovoCodice
    case modificaPersona(Persona)

    var id: String {
        switch self {
        case .impegno(let i, _): "i" + i.id.uuidString
        case .persona(let p): "p" + p.id.uuidString
        case .modificaPersona(let p): "m" + p.id.uuidString
        case .nuovaPersona: "np"
        case .assistente: "a"
        case .codice: "c"
        case .nuovoCodice: "nc"
        }
    }
}

@MainActor
@Observable
final class Modello {
    var dati: DatiAgenda { didSet { salva() } }
    var sezione: Sezione = .agenda
    var giorno = Giorno.oggi
    var nota = "i0"
    var lettera = "0.0"
    var cerca = ""
    var pagFoto = "f0"
    var scheda: SchedaAgenda?
    var visore: FotoAperta?
    /// Apre la fotocamera su un modo, oppure il risultato di una foto già salvata
    var camera: ModoFoto?
    var mostrata: FotoSalvata?
    var aperta = false
    /// Quello che la barra della penna chiede alla pagina degli appunti
    enum Richiesta { case penna, tastiera, titolo, fine }
    var richiesta: Richiesta?
    /// Si sta scrivendo con la tastiera in un appunto
    var scrivendo = false

    @ObservationIgnored let avvisi = Avvisi()
    @ObservationIgnored let penna = Penna()
    @ObservationIgnored let libroGiorni = GuidaLibro()
    @ObservationIgnored let libroAppunti = GuidaLibro()
    @ObservationIgnored let libroRubrica = GuidaLibro()
    @ObservationIgnored let libroFoto = GuidaLibro()
    @ObservationIgnored private let archivio = Archivio<DatiAgenda>("agenda")
    @ObservationIgnored private var salvabile = true

    init() {
        #if DEBUG
        if Prova.attiva {
            salvabile = false
            dati = Prova.dati()
            Tocco.acceso = false
            return
        }
        #endif
        dati = archivio.leggi() ?? DatiAgenda()
        Tocco.acceso = dati.scelte.vibra
    }

    private func salva() {
        guard salvabile else { return }
        Tocco.acceso = dati.scelte.vibra
        archivio.salva { [weak self] in self?.dati ?? DatiAgenda() }
    }

    /// Prima che l'app vada via si scrive subito tutto.
    func salvaSubito() {
        guard salvabile else { return }
        archivio.subito(dati, aspetta: true)
    }

    // MARK: Giorni

    func impegni(_ k: String) -> [Impegno] { dati.impegni.filter { $0.giorno == k }.sorted { ($0.ora, $0.titolo) < ($1.ora, $1.titolo) } }

    func vai(a k: String) {
        guard k != giorno else { return }
        if sezione == .agenda { libroGiorni.vai(k) } else { giorno = k }
    }

    func segna(_ i: Impegno) {
        dati.impegni.removeAll { $0.id == i.id }
        dati.impegni.append(i)
        Promemoria.programma(i)
        if sezione == .agenda { vai(a: i.giorno) }
    }

    func cancella(_ i: Impegno) {
        dati.impegni.removeAll { $0.id == i.id }
        Promemoria.togli(i)
    }

    // MARK: Appunti

    /// La pagina «n<id>.<foglio>» o l'indice «i<numero>»
    func appunto(_ k: String) -> (indice: Int, foglio: Int)? {
        guard k.hasPrefix("n") else { return nil }
        let p = k.dropFirst().split(separator: ".")
        guard p.count == 2, let n = Int(p[1]), let i = dati.appunti.firstIndex(where: { $0.id.uuidString == p[0] }) else { return nil }
        return (i, n)
    }

    static func chiave(_ a: Appunto, _ foglio: Int = 0) -> String { "n\(a.id.uuidString).\(foglio)" }

    func nuovoAppunto() {
        let a = Appunto(giorno: Giorno.oggi)
        dati.appunti.insert(a, at: 0)
        let k = Self.chiave(a)
        if sezione == .appunti { libroAppunti.vai(k, verso: 1) } else { nota = k; sezione = .appunti }
        Task {
            try? await Task.sleep(for: .milliseconds(560))
            if nota == k { richiesta = .penna }
        }
    }

    /// Toglie l'appunto aperto; con Annulla torna dov'era.
    func cancellaAppunto() {
        guard let (i, _) = appunto(nota) else { return }
        let a = dati.appunti[i], k = nota
        penna.dimentica()
        penna.chiudi()
        let dopo = dati.appunti.indices.contains(i + 1) ? Self.chiave(dati.appunti[i + 1]) : i > 0 ? Self.chiave(dati.appunti[i - 1]) : "i0"
        nota = dopo
        dati.appunti.remove(at: i)
        avvisi.mostra("Tolto: " + (a.titolo.isEmpty ? "appunto" : a.titolo)) { [weak self] in
            guard let self else { return }
            dati.appunti.insert(a, at: min(i, dati.appunti.count))
            nota = k
        }
    }

    /// Cosa si manda quando si condivide l'appunto aperto: il testo se è scritto a tastiera,
    /// la pagina intera se c'è scrittura a mano o una foto (un PDF se i fogli sono più di uno).
    func daMandare(scala: CGFloat) -> [Any]? {
        guard let (i, _) = appunto(nota) else { return nil }
        let a = dati.appunti[i], conFoto = a.foto.map { f in dati.foto.contains { $0.id == f } } ?? false
        if a.inchiostro.isEmpty, !conFoto {
            let t = [a.titolo.pulita, a.testo.pulita].filter { !$0.isEmpty }.joined(separator: "\n\n")
            if t.isEmpty { avvisi.mostra("L'appunto è vuoto"); return nil }
            return [t]
        }
        let m = libroAppunti.misura
        guard m.width > 50 else { return nil }
        let fogli = max(Impagina.pagine(a.testo, largo: m.width - 74, alta: m.height, foto: conFoto).count, (a.inchiostro.keys.max() ?? 0) + 1)
        let pagine: [UIImage] = (0..<fogli).compactMap { f in
            let r = ImageRenderer(content: PaginaAppunto(modello: self, indice: i, foglio: f, misura: m, viva: false, scala: 3).frame(width: m.width, height: m.height)
                .background(Color.foglio).environment(\.colorScheme, .light))
            r.scale = 3
            r.isOpaque = true
            return r.uiImage
        }
        guard !pagine.isEmpty else { return nil }
        let nome = a.titolo.pulita.isEmpty ? "Appunto" : a.titolo.pulita
        if pagine.count > 1, let u = Lettura.pdf(pagine, nome: nome) { return [u] }
        return pagine
    }

    func elimina(_ f: FotoSalvata) {
        dati.foto.removeAll { $0.id == f.id }
        for i in dati.appunti.indices where dati.appunti[i].foto == f.id { dati.appunti[i].foto = nil }
        Fototeca.butta(f.file)
        if let t = f.tradotta { Fototeca.butta(t) }
    }

    func ingrandisci(_ f: FotoSalvata, da: CGRect = .zero) {
        guard let i = Fototeca.piena(f.tradotta ?? f.file) else { return }
        visore = FotoAperta(immagine: i, titolo: f.nome, da: da)
    }

    func mostraPersona(_ p: Persona) {
        cerca = ""
        let g = Self.gruppo(p.nome)
        lettera = "\(g).0"
    }

    func parla(_ t: String) {
        guard dati.scelte.voce else { return }
        Voce.comune.di(t)
    }

    // MARK: Rubrica

    static let lettere = ["AB", "CD", "EF", "GH", "IJK", "LM", "NO", "PQ", "RS", "TUV", "WXYZ"]

    static func gruppo(_ nome: String) -> Int {
        let c = nome.piana.uppercased().prefix(1)
        guard !c.isEmpty else { return 10 }
        return lettere.firstIndex { $0.contains(c) } ?? 10
    }

    func persone(_ g: Int) -> [Persona] {
        dati.rubrica.filter { Self.gruppo($0.nome) == g }.sorted { $0.nome.localizedStandardCompare($1.nome) == .orderedAscending }
    }
}

/// I promemoria: notifiche del telefono, all'orario scelto.
enum Promemoria {
    static func programma(_ i: Impegno) {
        #if DEBUG
        if Prova.attiva { return }
        #endif
        togli(i)
        guard i.avviso > 0 else { return }
        let g = Giorno.data(i.giorno)
        guard let inizio = Giorno.calendario.date(byAdding: .minute, value: i.minuti, to: Giorno.calendario.startOfDay(for: g)),
              let quando = Giorno.calendario.date(byAdding: .minute, value: -i.avviso, to: inizio), quando > Date() else { return }
        let c = UNMutableNotificationContent()
        c.title = i.titolo
        c.body = "Alle " + i.ora.senzaZero
        c.sound = .default
        c.interruptionLevel = .timeSensitive
        let quandoC = Giorno.calendario.dateComponents([.year, .month, .day, .hour, .minute], from: quando)
        let r = UNNotificationRequest(identifier: i.id.uuidString, content: c, trigger: UNCalendarNotificationTrigger(dateMatching: quandoC, repeats: false))
        Task {
            let centro = UNUserNotificationCenter.current()
            guard (try? await centro.requestAuthorization(options: [.alert, .sound, .badge])) == true else { return }
            try? await centro.add(r)
        }
    }

    static func togli(_ i: Impegno) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [i.id.uuidString])
    }
}

#if DEBUG
extension Prova {
    @MainActor
    static func dati() -> DatiAgenda {
        var d = DatiAgenda()
        let o = Giorno.oggi
        func g(_ n: Int) -> String { Giorno.piu(o, n) }
        d.impegni = [Impegno(giorno: g(0), ora: "08:30", titolo: "Riunione ufficio traffico", avviso: 10), Impegno(giorno: g(0), ora: "11:00", titolo: "Banca", avviso: 30),
                     Impegno(giorno: g(0), ora: "11:30", titolo: "Officina, revisione bilico", avviso: 30), Impegno(giorno: g(0), ora: "16:00", titolo: "Telefonata fornitore gasolio", avviso: 10),
                     Impegno(giorno: g(1), ora: "10:00", titolo: "Assicurazione mezzi", avviso: 60), Impegno(giorno: g(1), ora: "13:00", titolo: "Pranzo con Matteo e Pier", avviso: 30),
                     Impegno(giorno: g(2), ora: "20:30", titolo: "Cena di Natale", avviso: 60)]
        var a = Appunto(titolo: "Telefonate", testo: "", giorno: g(0))
        let punti = stride(from: 0.0, to: 200, by: 4).map { t in
            PKStrokePoint(location: CGPoint(x: 80 + t, y: 110 + 14 * sin(t / 9)), timeOffset: t / 200, size: CGSize(width: 3, height: 3), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        let s = PKStroke(ink: PKInk(.pen, color: Penna.colori[0]), path: PKStrokePath(controlPoints: punti, creationDate: Date()))
        a.inchiostro = [0: PKDrawing(strokes: [s]).dataRepresentation()]
        a.largo = 384
        d.appunti = [a, Appunto(titolo: "Gomme invernali", testo: "Chiedere preventivo per sei motrici.\nSentire anche il secondo gommista.", giorno: g(-1)),
                     Appunto(titolo: "Capannone", testo: "Portone 3: la fotocellula non legge. Chiamare il tecnico dopo le feste.", giorno: g(-3)),
                     Appunto(titolo: "Idee 2027", testo: "Mezzo fisso per ogni autista.\nTelefoni nuovi per i giri.", giorno: g(-6))]
        d.rubrica = [Persona(nome: "Assicurazione", ruolo: "Agenzia", telefono: "02 5550 0142"), Persona(nome: "Banca", ruolo: "Direttore di filiale", telefono: "02 5550 0167"),
                     Persona(nome: "Commercialista", ruolo: "Studio", telefono: "0965 5550 118"), Persona(nome: "Gommista", ruolo: "Fornitore", telefono: "02 5550 0193"),
                     Persona(nome: "Matteo", ruolo: "Famiglia", telefono: "333 5550 121"), Persona(nome: "Officina", ruolo: "Revisioni", telefono: "02 5550 0175"),
                     Persona(nome: "Pier", ruolo: "Famiglia", telefono: "333 5550 134")]
        func finta(_ c1: UIColor, _ c2: UIColor, _ t: String) -> String {
            let m = CGSize(width: 900, height: 1200)
            let i = UIGraphicsImageRenderer(size: m, format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }()).image { x in
                c1.setFill(); x.fill(CGRect(origin: .zero, size: m))
                c2.setFill(); x.fill(CGRect(x: 150, y: 180, width: 600, height: 840))
                (t as NSString).draw(in: CGRect(x: 200, y: 260, width: 500, height: 700), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 60), .foregroundColor: UIColor.black])
            }
            return Fototeca.salva(i)
        }
        d.foto = [FotoSalvata(modo: .scansiona, giorno: g(-1), file: finta(.brown, .white, "DOCUMENTO DI TRASPORTO"), nome: "Documento di trasporto"),
                  FotoSalvata(modo: .riconosci, giorno: g(-4), file: finta(.lightGray, .systemGreen, "Pigna"), nome: "Pigna in ceramica siciliana", dati: [.init(nome: "Materiale", valore: "Ceramica smaltata"), .init(nome: "Origine", valore: "Sicilia")], ricerca: "pigna ceramica siciliana verde"),
                  FotoSalvata(modo: .trascrivi, giorno: g(-6), file: finta(.white, .systemYellow, "Chiamare l'officina"), nome: "Appunto a mano", testo: "Chiamare l'officina: bilico\nGomme per 6 motrici"),
                  FotoSalvata(modo: .traduci, giorno: g(-7), file: finta(.gray, .white, "DELIVERY NOTICE"), nome: "Avviso di consegna", testo: "Scaricare alla banchina sul retro.", lingua: "Dall'inglese"),
                  FotoSalvata(modo: .riconosci, giorno: g(-12), file: finta(.darkGray, .gray, "315/80 R22.5"), nome: "Pneumatico per autocarro")]
        d.appunti[1].foto = d.foto[4].id
        if let n = nome, n.hasSuffix("-vergata") { d.scelte.carta = 1 } else if let n = nome, n.hasSuffix("-cotone") { d.scelte.carta = 2 }
        return d
    }
}
#endif
