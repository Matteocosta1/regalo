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

    /// Salva poco dopo l'ultima modifica, fuori dal filo principale.
    func salva(_ dati: @escaping () -> Dati) {
        attesa?.cancel()
        attesa = Task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            subito(dati())
        }
    }

    func subito(_ dati: Dati) {
        attesa?.cancel()
        guard let d = try? JSONEncoder().encode(dati) else { return }
        let f = file
        Cartella.coda.async { try? d.write(to: f, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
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
}

/// Le fotografie salvate: piena misura su disco, miniature pronte in memoria.
@MainActor
enum Fototeca {
    private static let memoria: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.totalCostLimit = 60_000_000
        return c
    }()

    static func salva(_ i: UIImage, lato: CGFloat = 2400) -> String {
        let nome = UUID().uuidString + ".jpg"
        let r = ridotta(i, lato: lato)
        if let d = r.jpegData(compressionQuality: 0.86) {
            try? d.write(to: Cartella.immagine(nome), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
        return nome
    }

    static func piena(_ nome: String) -> UIImage? { UIImage(contentsOfFile: Cartella.immagine(nome).path) }

    /// Miniatura decodificata, della misura giusta per lo schermo.
    static func mini(_ nome: String, lato: CGFloat = 220) -> UIImage? {
        let k = "\(nome)-\(Int(lato))" as NSString
        if let i = memoria.object(forKey: k) { return i }
        let o: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                  kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: lato * 3]
        guard let s = CGImageSourceCreateWithURL(Cartella.immagine(nome) as CFURL, nil),
              let c = CGImageSourceCreateThumbnailAtIndex(s, 0, o as CFDictionary) else { return nil }
        let i = UIImage(cgImage: c, scale: 3, orientation: .up)
        memoria.setObject(i, forKey: k, cost: c.width * c.height * 4)
        return i
    }

    static func butta(_ nome: String) {
        let u = Cartella.immagine(nome)
        Cartella.coda.async { try? FileManager.default.removeItem(at: u) }
    }

    static func ridotta(_ i: UIImage, lato: CGFloat) -> UIImage {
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
