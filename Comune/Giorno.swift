import Foundation

// MARK: - Date

enum Giorno {
    static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "it_IT")
        c.timeZone = .current
        c.firstWeekday = 2
        return c
    }()

    private static func formato(_ f: String) -> DateFormatter {
        let d = DateFormatter()
        d.calendar = calendario
        d.locale = Locale(identifier: "it_IT")
        d.dateFormat = f
        return d
    }

    private static let chiaveF = formato("yyyy-MM-dd")
    private static let nomeF = formato("EEEE")
    private static let dataF = formato("d MMMM yyyy")
    private static let breveF = formato("d MMMM")

    static func chiave(_ d: Date) -> String { chiaveF.string(from: d) }
    static func data(_ k: String) -> Date { chiaveF.date(from: k) ?? Date() }
    static var oggi: String { chiave(Date()) }
    static func piu(_ k: String, _ n: Int) -> String { chiave(calendario.date(byAdding: .day, value: n, to: data(k)) ?? data(k)) }
    static func nome(_ k: String) -> String { nomeF.string(from: data(k)).maiuscola }
    static func esteso(_ k: String) -> String { dataF.string(from: data(k)) }
    static func breve(_ k: String) -> String { breveF.string(from: data(k)) }
    static func numero(_ k: String) -> Int { calendario.component(.day, from: data(k)) }
    /// Lunedì = 0 … domenica = 6
    static func posto(_ k: String) -> Int { (calendario.component(.weekday, from: data(k)) + 5) % 7 }
    static var ora: Int { calendario.component(.hour, from: Date()) }

    static var saluto: String {
        let h = ora
        return h >= 5 && h < 13 ? "Buongiorno" : h >= 13 && h < 18 ? "Buon pomeriggio" : "Buonasera"
    }
}

extension String {
    var maiuscola: String { self.prefix(1).uppercased() + dropFirst() }
    var pulita: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    /// Senza accenti e in minuscolo, per confrontare.
    var piana: String { folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT")).lowercased() }

    /// «08:30» → «8:30», «16:00» → «16»
    var senzaZero: String {
        var s = hasPrefix("0") ? String(dropFirst()) : self
        if s.hasSuffix(":00") { s.removeLast(3) }
        return s
    }
}
