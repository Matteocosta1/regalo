import Foundation

/// Capisce le frasi dell'agenda senza internet: «segna giovedì alle 10 il commercialista».
enum Frasario {
    enum Comando: Equatable {
        case segna(giorno: String, ora: String, titolo: String)
        case segnaVuoto
        case leggi(giorno: String, nome: String)
        case numero(String)
        case foto(Int)
        case altro
    }

    static let settimana = ["lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato", "domenica"]
    private static let mesi = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"]
    private static let numeri = ["una": 1, "un": 1, "uno": 1, "due": 2, "tre": 3, "quattro": 4, "cinque": 5, "sei": 6, "sette": 7, "otto": 8, "nove": 9, "dieci": 10, "undici": 11, "dodici": 12]

    static func trova(_ t: String, _ r: String) -> [String]? {
        guard let e = try? NSRegularExpression(pattern: r, options: [.caseInsensitive]) else { return nil }
        let n = t as NSString
        guard let m = e.firstMatch(in: t, range: NSRange(location: 0, length: n.length)) else { return nil }
        return (0..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? "" : n.substring(with: m.range(at: $0)) }
    }

    private static func togli(_ t: inout String, _ pezzo: String) {
        if let r = t.range(of: pezzo, options: .caseInsensitive) { t.replaceSubrange(r, with: " ") }
    }

    static func capisci(_ frase: String, oggi: String = Giorno.oggi) -> Comando {
        var s = " " + frase.replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "[?!,;]", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\.(?=\\s|$)", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces) + " "

        if let v = trova(s, " (segna|segnami|segnare|aggiungi|aggiungimi|ricordami|ricorda|metti|mettimi|fissa|fissami|appuntamento|prenota) ") {
            if v[1].lowercased() != "appuntamento" { togli(&s, v[0]) }
            s = " " + s.trimmingCharacters(in: .whitespaces) + " "
            let g = giorno(&s, oggi) ?? oggi
            let o = ora(&s) ?? "09:00"
            var titolo = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
            while let m = trova(titolo, "^(in agenda|che devo|che ho|che|di|il|la|lo|l'|un|una|per|con scritto) ?"), !m[0].isEmpty, m[0].count < titolo.count, m[0].hasSuffix(" ") || m[1] == "l'" {
                titolo = String(titolo.dropFirst(m[0].count))
            }
            titolo = titolo.replacingOccurrences(of: " (in|nell'|sull') ?agenda$", with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
            return titolo.isEmpty ? .segnaVuoto : .segna(giorno: g, ora: o, titolo: titolo.maiuscola)
        }
        if trova(s, " (traduci|tradurre|traduzione) ") != nil { return .foto(3) }
        if trova(s, " (trascrivi|trascrivere|scritto a mano) ") != nil { return .foto(2) }
        if trova(s, " (scansiona|scansionare|scansione|scanner) ") != nil { return .foto(1) }
        if trova(s, " (cos'è|che cos'è|cosa è|cos'e|riconosci|fotografa|quanto vale) ") != nil { return .foto(0) }
        if trova(s, " (numero|telefono|telefona|chiama|chiamare) ") != nil { return .numero(s.trimmingCharacters(in: .whitespaces)) }
        if trova(s, " (oggi|domani|dopodomani|impegni|impegno|appuntamenti|giornata|agenda|leggi|cosa ho|che ho|devo fare|luned[iì]|marted[iì]|mercoled[iì]|gioved[iì]|venerd[iì]|sabato|domenica) ") != nil {
            let g = giorno(&s, oggi) ?? oggi
            let n = g == oggi ? "oggi" : g == Giorno.piu(oggi, 1) ? "domani" : Giorno.nome(g).lowercased() + " " + String(Giorno.numero(g))
            return .leggi(giorno: g, nome: n)
        }
        return .altro
    }

    /// Trova il giorno nella frase e lo toglie dal testo.
    static func giorno(_ s: inout String, _ oggi: String) -> String? {
        if trova(s, " dopodomani ") != nil { togli(&s, " dopodomani "); return Giorno.piu(oggi, 2) }
        if trova(s, " domani ") != nil { togli(&s, " domani "); return Giorno.piu(oggi, 1) }
        if trova(s, " (oggi|stasera|stamattina|stamani) ") != nil {
            for p in [" oggi ", " stamattina ", " stamani "] { togli(&s, p) }
            return oggi
        }
        if let m = trova(s, " (tra|fra) (\\w+) (giorni|giorno|settimane|settimana) "), let n = Int(m[2]) ?? numeri[m[2].lowercased()] {
            togli(&s, m[0])
            return Giorno.piu(oggi, m[3].lowercased().hasPrefix("sett") ? n * 7 : n)
        }
        // il 3 gennaio · il 28
        if let m = trova(s, " (?:il |l')?(\\d{1,2}|primo)(?:°)? (\(mesi.joined(separator: "|"))) "), let n = m[1].lowercased() == "primo" ? 1 : Int(m[1]), let me = mesi.firstIndex(of: m[2].lowercased()) {
            togli(&s, m[0])
            var c = DateComponents()
            c.year = Giorno.calendario.component(.year, from: Giorno.data(oggi)); c.month = me + 1; c.day = n
            var k = Giorno.chiave(Giorno.calendario.date(from: c) ?? Giorno.data(oggi))
            if k < oggi { c.year = (c.year ?? 0) + 1; k = Giorno.chiave(Giorno.calendario.date(from: c) ?? Giorno.data(oggi)) }
            return k
        }
        let p = s.piana
        for (i, g) in settimana.enumerated() where trova(p, " \(g.piana) ") != nil {
            if let m = trova(s, " (?:prossimo |prossima )?(\(g)|\(g.piana))(?: prossimo| prossima)? ") { togli(&s, m[0]) }
            var n = (i - Giorno.posto(oggi) + 7) % 7
            if n == 0 { n = 7 }
            return Giorno.piu(oggi, n)
        }
        if let m = trova(s, " il (\\d{1,2}) "), let n = Int(m[1]), (1...31).contains(n) {
            togli(&s, m[0])
            var c = Giorno.calendario.dateComponents([.year, .month], from: Giorno.data(oggi))
            for _ in 0..<13 {
                c.day = n
                if let d = Giorno.calendario.date(from: c), Giorno.calendario.component(.day, from: d) == n, Giorno.chiave(d) >= oggi { return Giorno.chiave(d) }
                c.month = (c.month ?? 1) + 1
                if (c.month ?? 1) > 12 { c.month = 1; c.year = (c.year ?? 0) + 1 }
            }
        }
        return nil
    }

    /// Trova l'ora nella frase e la toglie dal testo.
    static func ora(_ s: inout String) -> String? {
        if trova(s, " a mezzogiorno ") != nil { togli(&s, " a mezzogiorno "); return "12:00" }
        let parole = numeri.keys.sorted { $0.count > $1.count }.joined(separator: "|")
        guard let m = trova(s, " (?:all[e']|verso le|dalle) ?(\\d{1,2}|\(parole))(?:(?:[:.]| e )(\\d{2}))?( e mezz[ao]| e un quarto| e trenta| e quindici)?(?: in punto)?(?: (di mattina|del mattino|della mattina|del pomeriggio|di pomeriggio|di sera|della sera))? "),
              var h = Int(m[1]) ?? numeri[m[1].lowercased()], h < 25 else { return nil }
        togli(&s, m[0])
        var mi = Int(m[2]) ?? 0
        let r = m[3].lowercased()
        if r.contains("mezz") || r.contains("trenta") { mi = 30 } else if r.contains("quarto") || r.contains("quindici") { mi = 15 }
        let q = m[4].lowercased()
        if q.contains("pomeriggio") || q.contains("sera") { if h < 12 { h += 12 } } else if q.isEmpty, (1...6).contains(h) { h += 12 }
        if trova(s, " stasera ") != nil { if h < 12 { h += 12 }; togli(&s, " stasera ") }
        return String(format: "%02d:%02d", min(23, h), min(59, mi))
    }

    static func leggi(_ lista: [Impegno], _ nome: String) -> String {
        guard !lista.isEmpty else { return nome.maiuscola + " non ha impegni." }
        let quanti = lista.count == 1 ? "un impegno" : "\(lista.count) impegni"
        let voci: [String] = lista.map { "alle \($0.ora.senzaZero) \($0.titolo.minuscolaIniziale)" }
        var s = "\(nome.maiuscola) ha \(quanti): \(voci.joined(separator: ", "))."
        for (a, b) in zip(lista, lista.dropFirst()) where b.minuti - a.minuti < 45 {
            let d = b.minuti - a.minuti
            s += d == 0 ? " \(a.titolo) e \(b.titolo.minuscolaIniziale) sono alla stessa ora." : " Tra \(a.titolo.minuscolaIniziale) e \(b.titolo.minuscolaIniziale) ci sono solo \(d) minuti: Le conviene avvisare che potrebbe tardare."
            break
        }
        return s
    }
}

extension String {
    /// Minuscola la prima lettera, ma non le sigle (ASL, INPS).
    var minuscolaIniziale: String {
        guard let a = first, dropFirst().first?.isUppercase != true else { return self }
        return a.lowercased() + dropFirst()
    }
}
