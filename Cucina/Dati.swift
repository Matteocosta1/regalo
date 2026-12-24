import Observation
import PencilKit
import SwiftUI

// I dati della cucina: restano sul telefono.

struct DaComprare: Codable, Identifiable, Hashable {
    var id = UUID()
    var nome: String
    var preso = false
    var quanti = 1
    /// La ricetta che lo ha chiesto
    var per = ""
}

struct Ricetta: Codable, Identifiable, Hashable {
    var id = UUID()
    var nome: String
    var persone = 4
    var minuti = 30
    var ingredienti: [String] = []
    var passi: [String] = []
    /// Un acquerello dell'app («v-…») oppure una foto salvata
    var immagine: String?
    var aMano = false
    var inchiostro: [Int: Data] = [:]
    var largo: Double = 0
}

struct Controllato: Codable, Identifiable, Hashable {
    struct Riga: Codable, Hashable { var nome: String; var valore: String; /* 0 rosso, 1 giallo, 2 verde */ var livello: Int }
    var codice: String
    var nome: String
    var quantita: String
    var voto: Int
    var righe: [Riga]
    var id: String { codice }
}

struct Etichetta: Codable, Hashable { var nome: String; var x: Double; var y: Double }

struct ScelteCucina: Codable, Hashable {
    var nome = "signora Messina"
    var saluto = true
    var voce = true
    var presentazione = true
    var persone = 4
    var vibra = true
    var soliti = ["Latte", "Pane", "Uova", "Olio", "Pasta", "Caffè", "Acqua"]
}

struct DatiCucina: Codable {
    var frigo: [String] = []
    var fotoFrigo: String?
    var etichette: [Etichetta] = []
    var spesa: [DaComprare] = []
    var prodotti: [Controllato] = []
    var libro: [Ricetta] = Ricetta.prime
    var scelte = ScelteCucina()
    var ultimoSaluto = -1
}

extension Ricetta {
    /// Le quattro ricette già scritte nel libro.
    static let prime: [Ricetta] = [
        Ricetta(nome: "Pasta alla Norma", persone: 4, minuti: 45,
                ingredienti: ["400 g di maccheroni", "2 melanzane", "700 g di pomodori", "150 g di ricotta salata", "Basilico", "1 spicchio di aglio", "Olio"],
                passi: ["Tagliare le melanzane a fette, salarle e lasciarle scolare mezz'ora.", "Sciacquarle, asciugarle bene e friggerle in olio caldo.",
                        "Cuocere i pomodori con l'aglio e un filo d'olio per venti minuti, poi passarli.", "Scolare la pasta al dente e saltarla nel sugo con metà delle melanzane.",
                        "Servire con le altre melanzane, la ricotta salata grattugiata e il basilico."], immagine: "v-norma"),
        Ricetta(nome: "Sarde a beccafico", persone: 4, minuti: 50,
                ingredienti: ["800 g di sarde", "150 g di pangrattato", "40 g di uvetta", "40 g di pinoli", "Prezzemolo", "2 arance", "Alloro", "Olio"],
                passi: ["Pulire le sarde, aprirle a libro e lasciare la coda.", "Tostare il pangrattato in padella con poco olio.",
                        "Unire uvetta ammollata, pinoli, prezzemolo, sale e il succo di mezza arancia.",
                        "Mettere il ripieno sulle sarde, arrotolarle e chiuderle vicine in teglia, con una foglia di alloro fra una e l'altra.",
                        "Bagnare con il succo delle arance e un filo d'olio. In forno a 180° per venti minuti."], immagine: "v-sarde"),
        Ricetta(nome: "Arancini al ragù", persone: 6, minuti: 120,
                ingredienti: ["500 g di riso", "1 bustina di zafferano", "300 g di ragù", "100 g di piselli", "100 g di caciocavallo", "Farina", "Pangrattato", "Olio per friggere"],
                passi: ["Cuocere il riso con lo zafferano, asciutto, e lasciarlo raffreddare su un vassoio.", "Mescolare ragù e piselli, ben ristretti.",
                        "Con le mani bagnate fare una conca di riso, mettere ragù e caciocavallo, chiudere a punta.", "Passare in una pastella di acqua e farina, poi nel pangrattato.",
                        "Friggere in olio profondo, pochi alla volta, fino a doratura."], immagine: "v-arancini"),
        Ricetta(nome: "Torta al limone", persone: 8, minuti: 60,
                ingredienti: ["250 g di farina", "200 g di zucchero", "3 uova", "120 g di burro", "2 limoni", "60 ml di latte", "1 bustina di lievito"],
                passi: ["Montare le uova con lo zucchero finché sono chiare.", "Unire il burro fuso tiepido, il latte, la scorza e il succo dei limoni.",
                        "Aggiungere farina e lievito setacciati, senza smontare.", "Versare nello stampo imburrato. In forno a 170° per 40 minuti circa.",
                        "Lasciare raffreddare prima di toglierla dallo stampo."], immagine: "v-limoni")
    ]
}

enum Parte: Int, CaseIterable, Identifiable {
    case cucina, scanner, spesa, libro, scelte
    var id: Int { rawValue }
    var titolo: String { ["Cucina", "Scanner", "Spesa", "Libro delle ricette", "Impostazioni"][rawValue] }
    var breve: String { ["Cucina", "Scanner", "Spesa", "Libro", "Impostazioni"][rawValue] }
}

enum SchedaCucina: Identifiable {
    case piatto(String)
    case prodotto(Controllato)
    case ricetta(Ricetta, nuova: Bool)
    case guida(Parte)
    case assistente

    var id: String {
        switch self {
        case .piatto(let n): "d" + n
        case .prodotto(let p): "p" + p.codice
        case .ricetta(let r, _): "r" + r.id.uuidString
        case .guida(let p): "g\(p.rawValue)"
        case .assistente: "a"
        }
    }
}

/// Quanto si è scorso fra le sezioni: lo leggono solo le piccole parti che si muovono col dito.
@MainActor
@Observable
final class Scorrimento { var p: CGFloat = 0 }

struct Volo: Identifiable { let id = UUID(); let da: CGPoint; let a: CGPoint }

@MainActor
@Observable
final class Cambusa {
    enum Camera { case frigo, codice }

    var dati: DatiCucina { didSet { salva() } }
    var parte: Parte? = .cucina
    var pagina = "C"
    var scheda: SchedaCucina?
    var camera: Camera?
    var visore: FotoAperta?
    var web: PaginaWeb?
    var intro = true
    var entrata = 0
    var voli: [Volo] = []
    var salto = 0
    var giostra = 0
    var apriMatita = 0

    @ObservationIgnored let scorri = Scorrimento()
    @ObservationIgnored let avvisi = Avvisi()
    @ObservationIgnored let penna = Penna()
    @ObservationIgnored let libro = GuidaLibro()
    @ObservationIgnored var iconaSpesa = CGRect.zero
    @ObservationIgnored var piattoTesta = CGRect.zero
    @ObservationIgnored private let archivio = Archivio<DatiCucina>("cucina")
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
        dati = archivio.leggi() ?? DatiCucina()
        Tocco.acceso = dati.scelte.vibra
        intro = dati.scelte.presentazione
    }

    private func salva() {
        guard salvabile else { return }
        Tocco.acceso = dati.scelte.vibra
        archivio.salva { [weak self] in self?.dati ?? DatiCucina() }
    }

    func salvaSubito() {
        guard salvabile else { return }
        archivio.subito(dati, aspetta: true)
    }

    // MARK: Spesa

    func inLista(_ n: String) -> Bool { dati.spesa.contains { !$0.preso && $0.nome.piana == n.piana } }
    var daPrendere: Int { dati.spesa.lazy.filter { !$0.preso }.count }

    func compra(_ n: String, per: String = "") {
        let n = n.pulita.maiuscola
        guard !n.isEmpty, !inLista(n) else { return }
        withAnimation(.spring(duration: 0.34, bounce: 0.1)) { dati.spesa.insert(DaComprare(nome: n, per: per), at: 0) }
    }

    /// Il limone parte dal tasto e vola nella Spesa.
    func lancia(da: CGRect) {
        guard !UIAccessibility.isReduceMotionEnabled, da != .zero, iconaSpesa != .zero else { salto += 1; return }
        voli.append(Volo(da: CGPoint(x: da.midX, y: da.midY), a: CGPoint(x: iconaSpesa.midX, y: iconaSpesa.midY)))
    }

    func spunta(_ x: DaComprare) {
        guard let i = dati.spesa.firstIndex(where: { $0.id == x.id }) else { return }
        Tocco.lieve()
        withAnimation(.spring(duration: 0.34, bounce: 0.1)) { dati.spesa[i].preso.toggle() }
        if dati.spesa[i].preso, daPrendere == 0 { giostra += 1 }
    }

    func togli(_ x: [DaComprare], _ testo: String) {
        let prima = dati.spesa, id = Set(x.map(\.id))
        withAnimation(.spring(duration: 0.34, bounce: 0.1)) { dati.spesa.removeAll { id.contains($0.id) } }
        avvisi.mostra(testo) { [weak self] in
            guard let self else { return }
            let nuovi = dati.spesa.filter { n in !prima.contains { $0.id == n.id } }
            withAnimation(.spring(duration: 0.34, bounce: 0.1)) { self.dati.spesa = nuovi + prima }
        }
    }

    // MARK: Frigo e piatti

    func manca(_ p: Piatto) -> [String] { p.ingredienti.filter { !Dispensa.ce($0, in: dati.frigo) } }

    @ObservationIgnored private var fatte: (frigo: [String], giorno: String, piatti: [(Piatto, Int)])?

    /// I piatti da proporre: prima quelli che si possono fare subito. Si ricalcolano solo se cambia il frigo o il giorno.
    func proposte() -> [(Piatto, Int)] {
        let f = dati.frigo, g = Giorno.oggi
        if let x = fatte, x.frigo == f, x.giorno == g { return x.piatti }
        let v = scegliPiatti()
        fatte = (f, g, v)
        return v
    }

    private func scegliPiatti() -> [(Piatto, Int)] {
        guard !dati.frigo.isEmpty else {
            let g = Giorno.calendario.component(.dayOfYear, from: Date())
            let n = Piatto.tutti.count
            return (0..<6).map { (Piatto.tutti[(g * 7 + $0 * 13) % n], 0) }
        }
        return Piatto.tutti.map { ($0, manca($0).count) }
            .filter { $0.1 < $0.0.ingredienti.count && $0.1 <= 4 }
            .sorted { a, b in (a.1, -a.0.ingredienti.count, a.0.minuti) < (b.1, -b.0.ingredienti.count, b.0.minuti) }
            .prefix(10).map { $0 }
    }

    static func ricettaWeb(_ n: String) -> URL? {
        let q = n.lowercased().split { !($0.isLetter || $0.isNumber) }.joined(separator: "+")
        return URL(string: "https://www.giallozafferano.it/ricerca-ricette/" + (q.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "") + "/")
    }

    // MARK: Libro

    func ricetta(_ k: String) -> (indice: Int, foglio: Int)? {
        guard k.hasPrefix("r") else { return nil }
        let p = k.dropFirst().split(separator: ".")
        guard p.count == 2, let n = Int(p[1]), let i = dati.libro.firstIndex(where: { $0.id.uuidString == p[0] }) else { return nil }
        return (i, n)
    }

    static func chiave(_ r: Ricetta, _ n: Int = 0) -> String { "r\(r.id.uuidString).\(n)" }

    func nuovaAMano() {
        let r = Ricetta(nome: "Ricetta a mano", persone: 0, minuti: 0, aMano: true)
        dati.libro.append(r)
        libro.vai(Self.chiave(r))
        Task {
            try? await Task.sleep(for: .milliseconds(560))
            if pagina == Self.chiave(r) { apriMatita += 1 }
        }
    }

    func cancella(_ r: Ricetta) {
        guard let i = dati.libro.firstIndex(where: { $0.id == r.id }) else { return }
        let era = pagina
        penna.dimentica()
        penna.chiudi()
        pagina = i > 0 ? Self.chiave(dati.libro[i - 1]) : "I0"
        dati.libro.remove(at: i)
        avvisi.mostra("Tolta: " + r.nome) { [weak self] in
            guard let self else { return }
            dati.libro.insert(r, at: min(i, dati.libro.count))
            pagina = era
        }
    }

    // MARK: Voce

    func parla(_ t: String) {
        guard dati.scelte.voce else { return }
        Voce.comune.di(t)
    }

    /// Una frase diversa a ogni apertura, mai la stessa due volte di fila; alcune dipendono dall'ora.
    func benvenuto() {
        guard dati.scelte.saluto else { return }
        let h = Giorno.ora, n = dati.scelte.nome, s = Giorno.saluto + ", " + n + ". "
        var f = [s + "Che ci prepara di bello?", s + "Che cuciniamo oggi?", s + "Le serve qualcosa per la spesa?", s + "Cosa manca in frigorifero?",
                 "Bentornata, " + n + ". Diamo un'occhiata al frigo?", n.maiuscola + ", eccoci in cucina. Da dove cominciamo?"]
        if (9..<13).contains(h) { f.append(s + "Che prepariamo per pranzo?") }
        if (16..<21).contains(h) { f.append(s + "Che prepariamo per cena?") }
        var i = Int.random(in: 0..<f.count)
        if i == dati.ultimoSaluto { i = (i + 1) % f.count }
        dati.ultimoSaluto = i
        Voce.comune.di(f[i])
    }
}

#if DEBUG
extension Prova {
    @MainActor
    static func dati() -> DatiCucina {
        var d = DatiCucina()
        d.frigo = ["Latte", "Uova", "Ricotta", "Olive", "Basilico", "Melanzane", "Pomodori", "Parmigiano", "Arance", "Limoni", "Finocchi", "Zucchine"]
        let m = CGSize(width: 900, height: 1200), f = UIGraphicsImageRendererFormat()
        f.scale = 1
        d.fotoFrigo = Fototeca.salva(UIGraphicsImageRenderer(size: m, format: f).image { x in
            UIColor(hex: 0xE9F0F5).setFill(); x.fill(CGRect(origin: .zero, size: m))
            for (i, c) in [UIColor.systemRed, .systemGreen, .systemOrange, .systemYellow, .purple, .brown].enumerated() { c.setFill(); x.cgContext.fillEllipse(in: CGRect(x: 90 + (i % 3) * 260, y: 260 + (i / 3) * 380, width: 200, height: 200)) }
        })
        d.etichette = [Etichetta(nome: "Pomodori", x: 21, y: 30), Etichetta(nome: "Zucchine", x: 50, y: 30), Etichetta(nome: "Arance", x: 79, y: 30)]
        d.spesa = [DaComprare(nome: "Ricotta salata", per: "Pasta alla Norma"), DaComprare(nome: "Pane"), DaComprare(nome: "Latte", quanti: 2), DaComprare(nome: "Pomodori"), DaComprare(nome: "Caffè", preso: true)]
        d.prodotti = [Controllato(codice: "1", nome: "Passata di pomodoro", quantita: "700 g", voto: 88, righe: [.init(nome: "Zuccheri", valore: "4,2 g", livello: 2), .init(nome: "Sale", valore: "0,3 g", livello: 2), .init(nome: "Grassi saturi", valore: "0 g", livello: 2), .init(nome: "Additivi", valore: "0", livello: 2)]),
                      Controllato(codice: "2", nome: "Frollini al burro", quantita: "350 g", voto: 41, righe: [.init(nome: "Zuccheri", valore: "24 g", livello: 0), .init(nome: "Sale", valore: "0,6 g", livello: 1), .init(nome: "Grassi saturi", valore: "11 g", livello: 0), .init(nome: "Additivi", valore: "2", livello: 1)])]
        return d
    }
}
#endif
