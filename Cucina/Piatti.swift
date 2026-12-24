import Foundation

/// I piatti che l'app sa proporre da sola. Nome, difficoltà, tempo e ingredienti principali;
/// il procedimento si apre su Giallo Zafferano, dentro l'app.
struct Piatto: Identifiable, Hashable {
    let nome: String
    let difficolta: String
    let minuti: Int
    let ingredienti: [String]
    /// Parole per trovarlo anche con un nome diverso
    var altri: String = ""
    var id: String { nome }

    init(_ n: String, _ d: Int, _ m: Int, _ i: String, _ a: String = "") {
        nome = n
        difficolta = ["Molto facile", "Facile", "Media", "Difficile"][d]
        minuti = m
        ingredienti = i.components(separatedBy: ", ").map(\.maiuscola)
        altri = a
    }

    static let tutti: [Piatto] = [
        // Sicilia
        Piatto("Pasta alla Norma", 1, 45, "melanzane, pomodori, basilico, maccheroni, ricotta salata", "norma catanese"),
        Piatto("Caponata", 2, 60, "melanzane, pomodori, olive, sedano, cipolla, capperi, aceto", "caponatina siciliana"),
        Piatto("Arancini al ragù", 3, 120, "riso, zafferano, carne macinata, piselli, caciocavallo, pangrattato", "arancine"),
        Piatto("Sarde a beccafico", 2, 50, "sarde, pangrattato, uvetta, pinoli, prezzemolo, arance"),
        Piatto("Pasta con le sarde", 2, 60, "sarde, finocchietto, bucatini, uvetta, pinoli, cipolla, acciughe"),
        Piatto("Insalata di arance e finocchi", 0, 10, "arance, finocchi, olive"),
        Piatto("Involtini di pesce spada", 2, 45, "pesce spada, pangrattato, uvetta, pinoli, arance"),
        Piatto("Pesce spada alla ghiotta", 1, 40, "pesce spada, pomodori, olive, capperi, sedano, cipolla", "messinese"),
        Piatto("Sfincione", 2, 180, "farina, lievito, pomodori, cipolla, acciughe, caciocavallo, pangrattato"),
        Piatto("Panelle", 1, 50, "farina di ceci, prezzemolo, limoni"),
        Piatto("Parmigiana di melanzane", 2, 90, "melanzane, pomodori, mozzarella, parmigiano, basilico", "parmigiana"),
        Piatto("Pasta 'ncasciata", 2, 90, "maccheroni, melanzane, pomodori, carne macinata, caciocavallo, uova", "ncasciata messinese"),
        Piatto("Pesto alla trapanese", 0, 20, "pomodori, mandorle, aglio, basilico, pecorino", "trapanese busiate"),
        Piatto("Stigghiola di verdure", 1, 35, "cipollotti, pancetta, limoni"),
        Piatto("Cannoli siciliani", 3, 90, "ricotta, zucchero, farina, strutto, gocce di cioccolato, canditi", "cannolo"),
        Piatto("Cassata", 3, 180, "ricotta, pan di spagna, zucchero, pasta di mandorle, canditi", "cassata siciliana"),
        Piatto("Granita al limone", 0, 15, "limoni, zucchero", "granita"),
        Piatto("Biancomangiare", 1, 25, "latte di mandorla, zucchero, amido di mais, cannella"),
        // Primi
        Piatto("Spaghetti alla carbonara", 1, 25, "uova, guanciale, pecorino, spaghetti", "carbonara"),
        Piatto("Bucatini all'amatriciana", 1, 30, "guanciale, pomodori, pecorino, bucatini", "amatriciana"),
        Piatto("Cacio e pepe", 1, 20, "pecorino, tonnarelli", "cacio pepe"),
        Piatto("Spaghetti aglio e olio", 0, 15, "aglio, peperoncino, spaghetti, prezzemolo", "aglio olio peperoncino"),
        Piatto("Pasta al pomodoro", 0, 25, "pomodori, basilico, aglio, spaghetti", "spaghetti pomodoro sugo"),
        Piatto("Pasta al forno", 2, 80, "maccheroni, carne macinata, pomodori, mozzarella, parmigiano, besciamella", "anelletti timballo"),
        Piatto("Lasagne alla bolognese", 2, 150, "sfoglia all'uovo, carne macinata, pomodori, besciamella, parmigiano", "lasagna"),
        Piatto("Pasta e fagioli", 1, 60, "fagioli, ditalini, sedano, carote, cipolla, pomodori"),
        Piatto("Pasta e patate", 1, 45, "patate, pasta mista, sedano, cipolla, provola"),
        Piatto("Pasta con zucchine e ricotta", 0, 25, "zucchine, ricotta, pasta, basilico, parmigiano"),
        Piatto("Pasta al tonno", 0, 20, "tonno, pomodori, olive, capperi, spaghetti"),
        Piatto("Spaghetti alle vongole", 1, 30, "vongole, aglio, prezzemolo, vino bianco, spaghetti", "vongole"),
        Piatto("Risotto ai funghi", 2, 40, "riso, funghi, cipolla, brodo, parmigiano, burro"),
        Piatto("Risotto alla milanese", 2, 35, "riso, zafferano, cipolla, brodo, burro, parmigiano", "risotto zafferano"),
        Piatto("Risotto agli asparagi", 2, 40, "riso, asparagi, cipolla, brodo, burro, parmigiano"),
        Piatto("Gnocchi alla sorrentina", 1, 40, "gnocchi, pomodori, mozzarella, basilico, parmigiano", "gnocchi"),
        Piatto("Minestrone", 0, 60, "zucchine, carote, patate, sedano, cipolla, fagioli, pomodori"),
        Piatto("Zuppa di lenticchie", 0, 50, "lenticchie, carote, sedano, cipolla, pomodori", "lenticchie"),
        Piatto("Vellutata di zucca", 0, 40, "zucca, patate, cipolla, brodo, panna"),
        Piatto("Insalata di riso", 0, 30, "riso, tonno, olive, pomodori, mozzarella, uova, piselli"),
        // Uova e verdure
        Piatto("Frittata di zucchine", 1, 20, "uova, zucchine, parmigiano, basilico", "frittata"),
        Piatto("Frittata di cipolle", 0, 25, "uova, cipolla, parmigiano"),
        Piatto("Uova al pomodoro", 0, 20, "uova, pomodori, basilico, cipolla"),
        Piatto("Peperonata", 0, 40, "peperoni, cipolla, pomodori, basilico"),
        Piatto("Verdure grigliate", 0, 30, "zucchine, melanzane, peperoni, aglio, prezzemolo"),
        Piatto("Zucchine ripiene", 1, 60, "zucchine, carne macinata, uova, parmigiano, pangrattato"),
        Piatto("Peperoni ripieni", 1, 70, "peperoni, carne macinata, riso, uova, parmigiano"),
        Piatto("Carciofi ripieni", 2, 60, "carciofi, pangrattato, pecorino, aglio, prezzemolo"),
        Piatto("Insalata caprese", 0, 10, "pomodori, mozzarella, basilico", "caprese"),
        Piatto("Torta salata di spinaci", 1, 55, "pasta sfoglia, spinaci, ricotta, uova, parmigiano", "torta rustica"),
        Piatto("Patate al forno", 0, 55, "patate, rosmarino, aglio"),
        Piatto("Crocchè di patate", 1, 60, "patate, uova, parmigiano, prezzemolo, pangrattato", "crocchette cazzilli"),
        // Secondi
        Piatto("Polpette al sugo", 1, 50, "carne macinata, uova, pangrattato, parmigiano, pomodori", "polpette"),
        Piatto("Pollo alla cacciatora", 1, 60, "pollo, pomodori, cipolla, carote, sedano, vino bianco", "cacciatora"),
        Piatto("Petto di pollo al limone", 0, 20, "pollo, limoni, farina, burro", "scaloppine limone"),
        Piatto("Pollo al forno con patate", 0, 75, "pollo, patate, rosmarino, aglio"),
        Piatto("Cotolette alla palermitana", 1, 25, "vitello, pangrattato, caciocavallo, menta, aglio", "cotoletta impanata"),
        Piatto("Saltimbocca alla romana", 1, 20, "vitello, prosciutto, salvia, burro, vino bianco"),
        Piatto("Falsomagro", 3, 120, "manzo, carne macinata, uova, prosciutto, caciocavallo, pomodori", "farsumagru"),
        Piatto("Spezzatino con patate", 1, 120, "manzo, patate, carote, cipolla, brodo", "spezzatino"),
        Piatto("Salsiccia e friarielli", 0, 30, "salsiccia, friarielli, aglio, peperoncino"),
        Piatto("Arrosto di vitello", 2, 100, "vitello, carote, sedano, cipolla, rosmarino, vino bianco", "arrosto"),
        Piatto("Orata al forno", 1, 40, "orata, patate, limoni, aglio, prezzemolo", "pesce forno"),
        Piatto("Merluzzo alla mediterranea", 0, 30, "merluzzo, pomodori, olive, capperi, aglio", "baccalà"),
        Piatto("Calamari ripieni", 2, 60, "calamari, pangrattato, uova, pecorino, prezzemolo"),
        Piatto("Impepata di cozze", 1, 25, "cozze, aglio, prezzemolo, limoni", "cozze"),
        // Dolci
        Piatto("Torta al limone", 1, 60, "farina, zucchero, uova, burro, limoni, latte, lievito"),
        Piatto("Torta di mele", 1, 75, "mele, farina, zucchero, uova, burro, latte, lievito"),
        Piatto("Tiramisù", 1, 35, "mascarpone, uova, zucchero, savoiardi, caffè, cacao"),
        Piatto("Crostata di marmellata", 1, 70, "farina, burro, zucchero, uova, marmellata", "crostata"),
        Piatto("Ciambellone", 0, 55, "farina, zucchero, uova, latte, olio di semi, lievito", "ciambella"),
        Piatto("Panna cotta", 1, 20, "panna, zucchero, gelatina, vaniglia"),
        Piatto("Pane ai cereali", 2, 180, "farina, lievito, semi misti"),
        Piatto("Pizza margherita", 2, 150, "farina, lievito, pomodori, mozzarella, basilico", "pizza"),
        Piatto("Focaccia", 1, 150, "farina, lievito, rosmarino"),
        Piatto("Bruschette al pomodoro", 0, 15, "pane, pomodori, aglio, basilico", "bruschetta"),
    ]

    /// Il piatto che somiglia di più a quello che si è scritto.
    static func cerca(_ q: String) -> Piatto? {
        let p = Dispensa.parole(q)
        guard !p.isEmpty else { return nil }
        if let i = tutti.first(where: { $0.nome.piana == q.pulita.piana }) { return i }
        var meglio: (Piatto, Int)?
        for t in tutti {
            let n = Dispensa.parole(t.nome), a = Dispensa.parole(t.altri)
            let punti = p.reduce(0) { $0 + (n.contains($1) ? 3 : a.contains($1) ? 4 : 0) }
            // servono tutte le parole importanti, altrimenti si propone il piatto scritto dalla persona
            let copre = p.filter { n.contains($0) || a.contains($0) }.count
            if punti > 0, copre == p.count || (copre >= 2 && copre * 3 >= p.count * 2) || a.contains(where: { p.contains($0) }), punti > (meglio?.1 ?? 0) { meglio = (t, punti) }
        }
        return meglio?.0
    }
}

/// Ricorda i risultati già calcolati: gli stessi nomi si confrontano di continuo, mentre lo schermo si muove.
final class Ricordo<V>: @unchecked Sendable {
    private var cassetto: [String: V] = [:]
    private let serratura = NSLock()

    func prendi(_ k: String, _ calcola: (String) -> V) -> V {
        serratura.lock()
        let gia = cassetto[k]
        serratura.unlock()
        if let gia { return gia }
        let v = calcola(k)
        serratura.lock()
        if cassetto.count > 3000 { cassetto.removeAll() }
        cassetto[k] = v
        serratura.unlock()
        return v
    }
}

/// Confronta i nomi degli ingredienti: «Pomodori» e «pomodoro», «Petto di pollo» e «pollo».
enum Dispensa {
    private static let paroleNote = Ricordo<[String]>(), nomiNoti = Ricordo<String>(), repartiNoti = Ricordo<String>()

    private static let vuote: Set<String> = ["di", "del", "della", "dello", "dei", "degli", "delle", "al", "alla", "allo", "all", "ai", "agli", "alle", "con", "e", "in", "il", "lo", "la", "i", "gli", "le", "un", "una", "da", "per", "a", "d", "l", "fresco", "freschi", "fresca", "fresche", "ricetta", "pasta"]

    static func radice(_ p: String) -> String {
        var r = p
        if r.hasPrefix("pomodor") { return "pomodor" }
        if r.hasPrefix("spaghett") { return "spaghett" }
        if r.count > 3 { r.removeLast() }
        return r
    }

    static func parole(_ s: String) -> [String] { paroleNote.prendi(s, dividi) }

    private static func dividi(_ s: String) -> [String] {
        let tutte = s.piana.split { !$0.isLetter }.map(String.init).filter { !$0.isEmpty }
        let u = tutte.filter { !vuote.contains($0) }
        return (u.isEmpty ? tutte : u).map(radice)
    }

    /// C'è nel frigo? Tutte le parole dell'ingrediente devono comparire nel prodotto.
    static func ce(_ ingrediente: String, in prodotti: [String]) -> Bool {
        let i = parole(ingrediente)
        guard !i.isEmpty else { return false }
        return prodotti.contains { p in
            let q = parole(p)
            return i.allSatisfy(q.contains) && !(i == ["ricott"] && q.contains("salat"))
        }
    }

    /// «400 g di maccheroni» → «Maccheroni»
    static func nome(_ riga: String) -> String { nomiNoti.prendi(riga, spoglia) }

    private static func spoglia(_ riga: String) -> String {
        var s = riga.pulita
        let u = "kg|g|gr|ml|cl|l|litro|litri|cucchiai|cucchiaio|cucchiaini|cucchiaino|bustina|bustine|spicchi|spicchio|foglie|ciuffo|mazzetto|pizzico|bicchiere|fette|fetta"
        s = s.replacingOccurrences(of: "^(q\\.?\\s?b\\.?|un|una|uno|mezzo|mezza|qualche)\\s+(di\\s+)?", with: "", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: "^[\\d.,/½¼]+\\s*", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "^(?:(?:\(u))\\.?\\s+)?(?:di |d')?", with: "", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: "\\s*\\(.*\\)$", with: "", options: .regularExpression)
        return s.pulita.maiuscola
    }

    private static let reparti: [(String, String)] = [
        ("Ortofrutta", "melanzan|pomodor|zucchin|aranc|limon|finocch|basilic|sedano|cipoll|aglio|carot|insalat|lattug|rucola|patat|\\bmel[ae]\\b|\\bper[ae]\\b|banan|fragol|pesch|uva\\b|prezzemol|peperon|frutta|verdur|zucca|spinac|carciof|cavol|broccol|fung|asparag|radicch|pisell|menta|salvia|rosmarino|avocado|cetriol|kiwi|mandarin|friariell"),
        ("Latticini", "latte|uov|ricotta|parmigian|pecorin|burro|yogurt|mozzarell|formagg|panna|caciocavall|provol|scamorz|stracchin|gorgonzol|mascarpon|grana"),
        ("Carne e pesce", "pollo|manzo|carne|pesce|tonno fresco|sard[ea]|salsicc|prosciutt|guancial|vitell|maial|tacchin|pancett|speck|salam|bresaol|orata|merluzz|calamar|cozz|vongol|gamber|salmon|wurstel"),
        ("Dispensa", "pasta|maccheron|spaghett|bucatin|penne|rigaton|riso|pane|pangratt|caff|olio|\\bsale\\b|zuccher|farina|passata|capper|olive|frollin|biscott|aceto|pelati|tonno|legum|fagiol|lenticch|ceci|lievit|marmellat|miele|cioccolat|cacao|cereal|fette biscottate|cracker|brodo|dado|spezi|pepe|uvetta|pinoli|mandorl|zafferan"),
        ("Bevande", "acqua|vino|aranciata|birra|succo|cola|spumant|prosecco|\\bt[eè]\\b"),
        ("Casa", "detersiv|sapon|carta igienica|scottex|carta forno|allumini|pellicol|sacchett|spugn|candeggin|ammorbident|shampoo|dentifric|fazzolett|tovagliol")
    ]
    static var ordine: [String] { reparti.map(\.0) + ["Altro"] }

    static func reparto(_ n: String) -> String { repartiNoti.prendi(n, scaffale) }

    private static func scaffale(_ n: String) -> String {
        let p = n.lowercased()
        return reparti.first { p.range(of: $0.1, options: .regularExpression) != nil }?.0 ?? "Altro"
    }
}
