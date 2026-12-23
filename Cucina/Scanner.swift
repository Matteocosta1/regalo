import Foundation

/// Il controllo dei prodotti dal codice a barre, con Open Food Facts (gratuito e aperto).
/// Il voto da 0 a 100: 60% qualità nutrizionale, 30% additivi, 10% biologico.
enum Scanner {
    enum Esito { case trovato(Controllato), sconosciuto, rete }

    private static let alti: Set<String> = ["e249", "e250", "e251", "e252", "e171", "e320", "e321", "e102", "e104", "e110", "e122", "e124", "e129", "e150d", "e951"]
    private static let moderati: Set<String> = ["e150c", "e950", "e955", "e954", "e621", "e211", "e220", "e221", "e223", "e224", "e228", "e407", "e433", "e466", "e338", "e339", "e340", "e341", "e450", "e451", "e452", "e471"]

    private struct Risposta: Decodable { var status: Int?; var product: Prodotto? }
    private struct Prodotto: Decodable {
        var product_name: String?, product_name_it: String?, brands: String?, quantity: String?, nutriscore_grade: String?
        var nova_group: Numero?
        var additives_tags: [String]?, labels_tags: [String]?, categories_tags: [String]?
        var nutriments: [String: Numero]?
    }

    /// Open Food Facts scrive i numeri a volte come testo.
    private struct Numero: Decodable {
        var v: Double?
        init(from d: Decoder) throws {
            let c = try d.singleValueContainer()
            if let x = try? c.decode(Double.self) { v = x } else if let s = try? c.decode(String.self) { v = Double(s.replacingOccurrences(of: ",", with: ".")) }
        }
    }

    static func cerca(_ codice: String) async -> Esito {
        let c = codice.filter(\.isNumber)
        guard (6...14).contains(c.count), let u = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(c).json?fields=product_name,product_name_it,brands,quantity,nutriscore_grade,nova_group,additives_tags,labels_tags,categories_tags,nutriments") else { return .sconosciuto }
        var q = URLRequest(url: u, timeoutInterval: 12)
        q.setValue("InCucina/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        guard let (d, r) = try? await URLSession.shared.data(for: q) else { return .rete }
        if (r as? HTTPURLResponse)?.statusCode == 404 { return .sconosciuto }
        guard (r as? HTTPURLResponse)?.statusCode == 200 else { return .rete }
        guard let x = try? JSONDecoder().decode(Risposta.self, from: d), x.status == 1, let p = x.product else { return .sconosciuto }
        return .trovato(valuta(p, c))
    }

    private static func valuta(_ p: Prodotto, _ codice: String) -> Controllato {
        let additivi = Set((p.additives_tags ?? []).map { t -> String in
            let s = t.replacingOccurrences(of: "en:", with: "").lowercased()
            return s.replacingOccurrences(of: "^(e\\d+[a-d]?)(i{1,3}|iv|v)$", with: "$1", options: .regularExpression)
        })
        let nova = Int(p.nova_group?.v ?? 0)
        let nutri: Double = ["a": 100, "b": 78, "c": 55, "d": 30, "e": 8][(p.nutriscore_grade ?? "").lowercased()] ?? (nova > 0 ? [0, 80, 65, 45, 25][min(4, nova)] : 50)
        let na = additivi.intersection(alti).count, nm = additivi.intersection(moderati).count
        let bio = (p.labels_tags ?? []).contains { $0.range(of: "(^|:)(organic|bio|biologico|eu-organic)$", options: .regularExpression) != nil }
        var v = nutri * 0.6 + max(0, 100 - Double(na) * 60 - Double(nm) * 20) * 0.3
        v += bio ? 10 : 0
        v -= nova == 4 ? 10 : 0
        var voto = Int(v.rounded())
        if na > 0 { voto = min(voto, 49) }
        voto = max(0, min(100, voto))

        let beve = (p.categories_tags ?? []).contains { $0.hasSuffix("beverages") } && !(p.categories_tags ?? []).contains { $0.hasSuffix("dairies") }
        let n = p.nutriments ?? [:]
        var righe: [Controllato.Riga] = []
        // soglie per 100 g (dimezzate per le bevande), come nei semafori nutrizionali
        for (nome, chiave, basso, alto) in [("Zuccheri", "sugars_100g", 5.0, 22.5), ("Sale", "salt_100g", 0.3, 1.5), ("Grassi saturi", "saturated-fat_100g", 1.5, 5.0)] {
            guard let x = n[chiave]?.v else { continue }
            let k = beve ? 0.5 : 1
            righe.append(.init(nome: nome, valore: numero(x) + " g", livello: x <= basso * k ? 2 : x <= alto * k ? 1 : 0))
        }
        righe.append(.init(nome: "Additivi", valore: "\(additivi.count)", livello: na > 0 ? 0 : nm > 0 || additivi.count > 2 ? 1 : 2))
        let nome = [p.product_name_it, p.product_name, p.brands].compactMap { $0?.pulita }.first { !$0.isEmpty } ?? "Prodotto"
        return Controllato(codice: codice, nome: nome.maiuscola, quantita: p.quantity?.pulita ?? "", voto: voto, righe: righe)
    }

    static func numero(_ x: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.maximumFractionDigits = 1
        return f.string(from: NSNumber(value: x)) ?? "\(x)"
    }

    static func parola(_ v: Int) -> String { v >= 75 ? "Ottimo" : v >= 50 ? "Buono" : v >= 25 ? "Mediocre" : "Scarso" }
}
