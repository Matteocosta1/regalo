import Foundation
import UIKit

/// Salva i dati sul telefono: un file JSON e una cartella di immagini. Niente server.
@MainActor
final class Archivio<Dati: Codable> {
    private let file: URL
    private var attesa: Task<Void, Never>?

    init(_ nome: String) {
        file = Cartella.base.appendingPathComponent(nome + ".json")
    }

    func leggi() -> Dati? {
        guard let d = try? Data(contentsOf: file) else { return nil }
        if let x = try? JSONDecoder().decode(Dati.self, from: d) { return x }
        // file illeggibile: lo si mette da parte, non lo si butta
        try? FileManager.default.copyItem(at: file, to: file.appendingPathExtension("rotto-\(Int(Date().timeIntervalSince1970))"))
        return nil
    }

    private struct Pacco: @unchecked Sendable { let dati: Dati }

    /// Salva poco dopo l'ultima modifica.
    func salva(_ dati: @escaping () -> Dati) {
        attesa?.cancel()
        attesa = Task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            subito(dati())
        }
    }

    /// Prepara e scrive il file lontano dallo schermo. Quando l'app sta per andare via (`aspetta`) si attende che sia scritto.
    func subito(_ dati: Dati, aspetta: Bool = false) {
        attesa?.cancel()
        let f = file, p = Pacco(dati: dati)
        let scrivi: @Sendable () -> Void = {
            guard let d = try? JSONEncoder().encode(p.dati) else { return }
            try? d.write(to: f, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
        if aspetta { Cartella.coda.sync(execute: scrivi) } else { Cartella.coda.async(execute: scrivi) }
    }
}

enum Cartella {
    static let coda = DispatchQueue(label: "archivio", qos: .utility)

    static let base: URL = {
        let u = URL.applicationSupportDirectory.appendingPathComponent("Dati", isDirectory: true)
        try? FileManager.default.createDirectory(at: u.appendingPathComponent("Immagini"), withIntermediateDirectories: true)
        return u
    }()

    static func immagine(_ nome: String) -> URL { base.appendingPathComponent("Immagini").appendingPathComponent(nome) }
    /// La copia piccola della foto, per album e pagine: si legge in un attimo.
    static func piccola(_ nome: String) -> URL { immagine("m-" + nome) }
}

/// Le fotografie salvate: piena misura su disco, miniature pronte in memoria.
@MainActor
enum Fototeca {
    private static let memoria: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.totalCostLimit = 60_000_000
        return c
    }()

    private nonisolated static let latoPiccolo: CGFloat = 780

    nonisolated static func salva(_ i: UIImage, lato: CGFloat = 2400) -> String {
        let nome = UUID().uuidString + ".jpg"
        let r = ridotta(i, lato: lato), p = ridotta(r, lato: latoPiccolo)
        let modo: Data.WritingOptions = [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        if let d = r.jpegData(compressionQuality: 0.86) { try? d.write(to: Cartella.immagine(nome), options: modo) }
        if let d = p.jpegData(compressionQuality: 0.84) { try? d.write(to: Cartella.piccola(nome), options: modo) }
        return nome
    }

    static func piena(_ nome: String) -> UIImage? { UIImage(contentsOfFile: Cartella.immagine(nome).path) }

    // Ridurre, salvare e aprire una foto intera costa decine di millisecondi: queste lo fanno lontano dallo schermo.
    static func metti(_ i: UIImage, lato: CGFloat = 2400) async -> String { await Task.detached(priority: .userInitiated) { salva(i, lato: lato) }.value }
    static func riduci(_ i: UIImage, lato: CGFloat) async -> UIImage { await Task.detached(priority: .userInitiated) { ridotta(i, lato: lato) }.value }
    static func apri(_ nome: String) async -> UIImage? {
        await Task.detached(priority: .userInitiated) { () -> UIImage? in
            let i = UIImage(contentsOfFile: Cartella.immagine(nome).path)
            return i?.preparingForDisplay() ?? i
        }.value
    }

    /// Miniatura decodificata, della misura giusta per lo schermo.
    static func mini(_ nome: String, lato: CGFloat = 220) -> UIImage? {
        let k = "\(nome)-\(Int(lato))" as NSString
        if let i = memoria.object(forKey: k) { return i }
        let o: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                  kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: lato * 3]
        let piccola = Cartella.piccola(nome), basta = lato * 3 <= latoPiccolo && FileManager.default.fileExists(atPath: piccola.path)
        guard let s = CGImageSourceCreateWithURL((basta ? piccola : Cartella.immagine(nome)) as CFURL, nil),
              let c = CGImageSourceCreateThumbnailAtIndex(s, 0, o as CFDictionary) else { return nil }
        let i = UIImage(cgImage: c, scale: 3, orientation: .up)
        memoria.setObject(i, forKey: k, cost: c.width * c.height * 4)
        return i
    }

    static func butta(_ nome: String) {
        let u = Cartella.immagine(nome), p = Cartella.piccola(nome)
        Cartella.coda.async {
            try? FileManager.default.removeItem(at: u)
            try? FileManager.default.removeItem(at: p)
        }
    }

    nonisolated static func ridotta(_ i: UIImage, lato: CGFloat) -> UIImage {
        let w = i.size.width * i.scale, h = i.size.height * i.scale, k = min(1, lato / max(w, h, 1))
        if k >= 1, i.imageOrientation == .up { return i }
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        f.preferredRange = .standard
        let m = CGSize(width: (w * k).rounded(), height: (h * k).rounded())
        return UIGraphicsImageRenderer(size: m, format: f).image { _ in i.draw(in: CGRect(origin: .zero, size: m)) }
    }
}

/// Il codice dell'agenda sta nel portachiavi del telefono.
enum Portachiavi {
    private static func voce(_ k: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: Bundle.main.bundleIdentifier ?? "regalo", kSecAttrAccount: k]
    }

    static func leggi(_ k: String) -> String? {
        var q = voce(k)
        q[kSecReturnData] = true
        var r: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess, let d = r as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    static func scrivi(_ k: String, _ v: String?) {
        SecItemDelete(voce(k) as CFDictionary)
        guard let v else { return }
        var q = voce(k)
        q[kSecValueData] = Data(v.utf8)
        q[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
}
