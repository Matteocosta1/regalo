import SwiftUI

@MainActor
struct AssistenteAgenda {
    let modello: Modello

    func rispondi(_ q: String) async -> String {
        let m = modello
        switch Frasario.capisci(q) {
        case .segnaVuoto:
            return "Mi dica cosa devo segnare, per esempio: segna giovedì alle 10 il commercialista."
        case .segna(let g, let o, let t):
            let i = Impegno(giorno: g, ora: o, titolo: t, avviso: m.dati.scelte.avviso)
            let vicino = m.impegni(g).first { abs($0.minuti - i.minuti) < 45 }
            m.segna(i)
            return "Segnato: \(Giorno.nome(g).lowercased()) \(Giorno.numero(g)) alle \(o.senzaZero), \(t.minuscolaIniziale)."
                + (vicino.map { " Attenzione, alle \($0.ora.senzaZero) ha già \($0.titolo.minuscolaIniziale)." } ?? "")
        case .leggi(let g, let n):
            return Frasario.leggi(m.impegni(g), n)
        case .numero(let f):
            let p = " " + f.piana + " "
            let trovata = m.dati.rubrica.filter { x in
                let n = x.nome.piana
                return p.contains(" \(n) ") || p.contains("'\(n) ") || n.split(separator: " ").contains { $0.count > 2 && (p.contains(" \($0) ") || p.contains("'\($0) ")) }
            }.max { $0.nome.count < $1.nome.count }
            guard let t = trovata else { return "Non trovo questo nome in rubrica." }
            if f.piana.contains("chiama") || f.piana.contains("telefona") {
                if let u = URL(string: "tel:" + t.telefono.filter { $0.isNumber || $0 == "+" }) { UIApplication.shared.open(u, options: [:], completionHandler: nil) }
                return "Chiamo \(t.nome)."
            }
            return "Il numero di \(t.nome) è \(t.telefono)."
        case .foto(let i):
            Task {
                try? await Task.sleep(for: .seconds(1.3))
                m.scheda = nil
                m.camera = ModoFoto.allCases[i]
            }
            return ["Lo inquadri e scatti: Le dico cos'è.", "Inquadri il documento e scatti.", "Inquadri la scritta e scatti.", "Inquadri il testo e scatti."][i]
        case .altro:
            guard Servizio.collegato else { return "Posso segnare un impegno, leggerLe la giornata, cercare un numero o aprire la fotocamera." }
            let prossimi = m.dati.impegni.filter { $0.giorno >= Giorno.oggi }.sorted { ($0.giorno, $0.ora) < ($1.giorno, $1.ora) }.prefix(25)
                .map { "\($0.giorno) \($0.ora) \($0.titolo)" }.joined(separator: "\n")
            do {
                return try await Servizio.chiedi(q, contesto: "Oggi è \(Giorno.nome(Giorno.oggi)) \(Giorno.esteso(Giorno.oggi)). La persona si chiama \(m.dati.scelte.nome). Impegni:\n\(prossimi)")
            } catch { return Servizio.spiega(error) }
        }
    }
}
