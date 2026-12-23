import SwiftUI

@MainActor
struct AssistenteCucina {
    let modello: Cambusa

    private func trova(_ s: String, _ r: String) -> [String]? {
        guard let e = try? NSRegularExpression(pattern: r, options: [.caseInsensitive]) else { return nil }
        let n = s as NSString
        guard let m = e.firstMatch(in: s, range: NSRange(location: 0, length: n.length)) else { return nil }
        return (0..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? "" : n.substring(with: m.range(at: $0)) }
    }

    private func dopo(_ s: Double, _ f: @escaping @MainActor () -> Void) {
        Task {
            try? await Task.sleep(for: .seconds(s))
            f()
        }
    }

    func rispondi(_ q: String) async -> String {
        let m = modello
        let s = " " + q.replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "[?.!;:]", with: "", options: .regularExpression).lowercased().pulita + " "

        if let x = trova(s, " (?:aggiungi|aggiungimi|compra|metti|mettimi|segna|segnami) (.+?) (?:alla|nella|in|sulla|per la) (?:lista della spesa|spesa|lista) ") ?? trova(s, " (?:devo comprare|compra|comprami|manca il|mancano le|è finito il|è finita la|sono finite le|sono finiti i) (.+?) $") {
            var messi: [String] = []
            for p in x[1].replacingOccurrences(of: " e ", with: ",").split(separator: ",") {
                let n = String(p).pulita.replacingOccurrences(of: "^(il |la |lo |l'|i |le |gli |un |una |un po' di |del |della |dello |dell'|dei |delle |degli )", with: "", options: .regularExpression).pulita
                if !n.isEmpty { messi.append(n); m.compra(n) }
            }
            if !messi.isEmpty { return "Fatto, ho messo " + elenco(messi) + " nella spesa." }
        }
        if trova(s, " (manca|mancano|serve|servono|occorre|occorrono|ingredienti) ") != nil, let p = piatto(in: s) {
            let v = m.manca(p)
            if v.isEmpty { return "Per \(p.nome.minuscola) ha già tutto." }
            for x in v { m.compra(x, per: p.nome) }
            return "Per \(p.nome.minuscola) \(v.count == 1 ? "manca" : "mancano") \(elenco(v.map { $0.lowercased() })). \(v.count == 1 ? "L'ho messo" : "Li ho messi") nella spesa."
        }
        if let x = trova(s, " (?:come si fa|come si fanno|come faccio|come preparo|come si prepara|come si preparano|ricetta (?:di|del|dello|della|dell'|dei|degli|delle|per)|voglio (?:fare|cucinare|preparare)) ?(?:il |lo |la |l'|i |gli |le |un |una )?(.+?) $") {
            let n = x[1]
            if let r = miaRicetta(n) {
                dopo(1.5) {
                    m.scheda = nil
                    m.vai(.libro)
                    dopo(0.5) { m.libro.vai(Cambusa.chiave(r)) }
                }
                return "Ce l'ha nel Suo libro delle ricette. Glielo apro."
            }
            dopo(1.4) { m.scheda = .piatto(n) }
            return "Subito. Le apro la ricetta di \(n) su Giallo Zafferano."
        }
        if trova(s, " (cosa devo comprare|cosa c'è nella spesa|leggi la spesa|leggimi la spesa|lista della spesa|cosa manca nella spesa|leggi la lista) ") != nil {
            let l = m.dati.spesa.filter { !$0.preso }.map { $0.nome.lowercased() + ($0.quanti > 1 ? " per \($0.quanti)" : "") }
            return l.isEmpty ? "La lista della spesa è vuota." : "In lista ci sono " + elenco(l) + "."
        }
        if trova(s, " (cucino|cuciniamo|preparo|prepariamo|mangio|mangiamo|stasera|pranzo|cena|ricetta|ricette|consigli|consiglio|consigliami) ") != nil {
            guard !m.dati.frigo.isEmpty else {
                if Servizio.collegato { return await libera(q) }
                let p = m.proposte().prefix(3).map { $0.0.nome.minuscola }
                return "Le propongo \(elenco(Array(p), "oppure")). Se fotografa il frigo, Le dico cosa può fare subito."
            }
            let v = m.proposte(), pronte = v.filter { $0.1 == 0 }.prefix(3).map { $0.0.nome.minuscola }, vicina = v.first { $0.1 > 0 }?.0
            var r = pronte.isEmpty ? "Con quello che ha in frigo non c'è una ricetta completa." : "Con quello che ha in frigo può fare subito \(elenco(Array(pronte), "oppure"))."
            if let p = vicina {
                let x = m.manca(p)
                r += " Per \(p.nome.minuscola) \(x.count == 1 ? "manca" : "mancano") \(elenco(x.map { $0.lowercased() }))."
            }
            return r
        }
        if let p = piatto(in: s), Dispensa.parole(s).count <= 4 {
            dopo(1.2) { m.scheda = .piatto(p.nome) }
            return "Le apro \(p.nome.minuscola)."
        }
        if Servizio.collegato { return await libera(q) }
        return "Posso consigliarLe una ricetta, aprirne una a Sua scelta, dirLe cosa manca o aggiungere un prodotto alla spesa."
    }

    private func libera(_ q: String) async -> String {
        let d = modello.dati
        let c = "La persona si chiama \(d.scelte.nome) e di solito cucina per \(d.scelte.persone). In frigo: \(d.frigo.isEmpty ? "non lo so" : d.frigo.joined(separator: ", ")). In lista della spesa: \(d.spesa.filter { !$0.preso }.map(\.nome).joined(separator: ", ")). Nel suo ricettario: \(d.libro.map(\.nome).joined(separator: ", "))."
        do { return try await Servizio.chiedi(q, contesto: c) } catch { return Servizio.spiega(error) }
    }

    private func miaRicetta(_ n: String) -> Ricetta? {
        let p = Set(Dispensa.parole(n).filter { $0.count > 3 })
        return modello.dati.libro.first { r in !p.isEmpty && p.isSubset(of: Set(Dispensa.parole(r.nome))) }
            ?? modello.dati.libro.first { r in Dispensa.parole(r.nome).contains { $0.count > 3 && p.contains($0) } && p.count == 1 }
    }

    /// Il piatto nominato nella frase.
    private func piatto(in s: String) -> Piatto? {
        let f = " " + s.piana + " "
        if let p = Piatto.tutti.first(where: { f.contains(" " + $0.nome.piana + " ") }) { return p }
        let inutili: Set<String> = ["manca", "mancano", "serve", "servono", "cosa", "che", "fare", "voglio", "per", "ingredienti", "occorre", "occorrono", "quali", "sono", "ho", "mi", "c'e", "devo", "avere"]
        let resto = f.split(separator: " ").map(String.init).filter { !inutili.contains($0) }.joined(separator: " ")
        return resto.isEmpty ? nil : Piatto.cerca(resto)
    }

    private func elenco(_ l: [String], _ e: String = "e") -> String {
        guard l.count > 1, let u = l.last else { return l.first ?? "" }
        return l.dropLast().joined(separator: ", ") + " \(e) " + u
    }
}

private extension String {
    /// «Pasta alla Norma» → «pasta alla Norma»
    var minuscola: String { prefixMinuscolo }
    private var prefixMinuscolo: String {
        guard let a = first else { return self }
        return a.lowercased() + dropFirst()
    }
}
