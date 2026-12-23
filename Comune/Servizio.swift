import Foundation
import UIKit

/// Il servizio che riconosce le foto e risponde alle domande libere. Ogni app ha il suo credito separato.
/// Finché non è collegato, tutto il resto dell'app funziona lo stesso.
enum Servizio {
    enum Guasto: Error { case spento, rete, finito, risposta }

    private static func voce(_ k: String) -> String? {
        let v = (Bundle.main.object(forInfoDictionaryKey: k) as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        return v.isEmpty || v.hasPrefix("$(") ? nil : v
    }

    static var collegato: Bool { voce("ServizioIndirizzo") != nil && voce("ServizioGettone") != nil }

    struct Oggetto: Decodable {
        struct Dato: Decodable { var nome: String; var valore: String }
        var nome: String
        var dati: [Dato]
        var ricerca: String
        var frase: String
    }

    struct Cosa: Decodable { var nome: String; var x: Double; var y: Double }
    struct Contenuto: Decodable { var prodotti: [Cosa] }
    struct Testo: Decodable { var testo: String }

    static func riconosci(_ i: UIImage) async throws -> Oggetto { try await chiama("riconosci", immagine: i) }
    static func frigo(_ i: UIImage) async throws -> [Cosa] {
        let f: Contenuto = try await chiama("frigo", immagine: i)
        return f.prodotti
    }
    static func trascrivi(_ i: UIImage) async throws -> String {
        let t: Testo = try await chiama("trascrivi", immagine: i)
        return t.testo
    }
    static func chiedi(_ domanda: String, contesto: String) async throws -> String {
        let t: Testo = try await chiama("chiedi", altro: ["domanda": domanda, "contesto": contesto])
        return t.testo
    }

    private static func chiama<R: Decodable>(_ cosa: String, immagine: UIImage? = nil, altro: [String: String] = [:]) async throws -> R {
        guard let base = voce("ServizioIndirizzo"), let g = voce("ServizioGettone"), let u = URL(string: "https://" + base) else { throw Guasto.spento }
        var corpo = altro
        corpo["cosa"] = cosa
        if let immagine {
            let r = await Fototeca.ridotta(immagine, lato: 1400)
            guard let d = r.jpegData(compressionQuality: 0.72) else { throw Guasto.risposta }
            corpo["immagine"] = d.base64EncodedString()
        }
        var q = URLRequest(url: u, timeoutInterval: 30)
        q.httpMethod = "POST"
        q.setValue("application/json", forHTTPHeaderField: "content-type")
        q.setValue(g, forHTTPHeaderField: "x-regalo")
        q.httpBody = try JSONEncoder().encode(corpo)
        let (d, r): (Data, URLResponse)
        do { (d, r) = try await URLSession.shared.data(for: q) } catch { throw Guasto.rete }
        let stato = (r as? HTTPURLResponse)?.statusCode ?? 0
        if stato == 429 { throw Guasto.finito }
        guard stato == 200, let x = try? JSONDecoder().decode(R.self, from: d) else { throw Guasto.risposta }
        return x
    }

    /// La frase da mostrare quando qualcosa non va.
    static func spiega(_ e: Error) -> String {
        switch e as? Guasto {
        case .spento: "Il riconoscimento non è ancora collegato."
        case .rete: "Manca la connessione. Riprovi fra poco."
        case .finito: "Per oggi le richieste sono finite. Riprovi domani."
        default: "Non ci sono riuscito. Riprovi."
        }
    }
}
