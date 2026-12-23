import CoreImage
import CoreImage.CIFilterBuiltins
import NaturalLanguage
import UIKit
import Vision

/// Tutto quello che il telefono sa leggere da solo in una foto, senza internet.
nonisolated enum Lettura {
    struct Riga: Sendable {
        var testo: String
        /// Riquadro da 0 a 1, con l'origine in alto a sinistra
        var dove: CGRect
        var certezza: Float
    }

    static func righe(_ i: UIImage) async -> [Riga] {
        guard let c = i.cgImage else { return [] }
        return await Task.detached(priority: .userInitiated) {
            let r = VNRecognizeTextRequest()
            r.recognitionLevel = .accurate
            r.usesLanguageCorrection = true
            r.automaticallyDetectsLanguage = true
            r.recognitionLanguages = ["it-IT", "en-US", "fr-FR", "de-DE", "es-ES"]
            try? VNImageRequestHandler(cgImage: c).perform([r])
            return (r.results ?? []).compactMap { o in
                guard let t = o.topCandidates(1).first else { return nil }
                let b = o.boundingBox
                return Riga(testo: t.string, dove: CGRect(x: b.minX, y: 1 - b.maxY, width: b.width, height: b.height), certezza: t.confidence)
            }
        }.value
    }

    /// Cerca il foglio nella foto, lo raddrizza e ne schiarisce la carta.
    static func documento(_ i: UIImage) async -> UIImage? {
        guard let c = i.cgImage else { return nil }
        return await Task.detached(priority: .userInitiated) { () -> UIImage? in
            let r = VNDetectDocumentSegmentationRequest()
            try? VNImageRequestHandler(cgImage: c).perform([r])
            guard let o = r.results?.first, o.confidence > 0.6 else { return nil }
            let im = CIImage(cgImage: c), e = im.extent
            func p(_ q: CGPoint) -> CGPoint { CGPoint(x: q.x * e.width, y: q.y * e.height) }
            let f = CIFilter.perspectiveCorrection()
            f.inputImage = im
            f.topLeft = p(o.topLeft); f.topRight = p(o.topRight); f.bottomLeft = p(o.bottomLeft); f.bottomRight = p(o.bottomRight)
            guard var u = f.outputImage, u.extent.width > 80, u.extent.height > 80 else { return nil }
            let m = CIFilter.documentEnhancer()
            m.inputImage = u
            m.amount = 1
            if let x = m.outputImage { u = x }
            guard let g = CIContext().createCGImage(u, from: u.extent.integral) else { return nil }
            return UIImage(cgImage: g)
        }.value
    }

    /// Dove sta l'oggetto principale.
    static func soggetto(_ i: UIImage) async -> CGRect {
        let tutto = CGRect(x: 0.12, y: 0.12, width: 0.76, height: 0.76)
        guard let c = i.cgImage else { return tutto }
        return await Task.detached(priority: .userInitiated) {
            let r = VNGenerateObjectnessBasedSaliencyImageRequest()
            try? VNImageRequestHandler(cgImage: c).perform([r])
            guard let o = r.results?.first?.salientObjects?.max(by: { $0.boundingBox.width * $0.boundingBox.height < $1.boundingBox.width * $1.boundingBox.height }) else { return tutto }
            let b = o.boundingBox
            return CGRect(x: b.minX, y: 1 - b.maxY, width: b.width, height: b.height).insetBy(dx: -0.03, dy: -0.03).intersection(CGRect(x: 0.03, y: 0.03, width: 0.94, height: 0.94))
        }.value
    }

    static func lingua(_ t: String) -> String? {
        let r = NLLanguageRecognizer()
        r.processString(t)
        return r.dominantLanguage?.rawValue
    }

    /// Le righe vicine diventano un solo blocco: così la frase si traduce intera.
    static func blocchi(_ r: [Riga]) -> [Riga] {
        var b: [(Riga, CGFloat)] = []
        for x in r.sorted(by: { $0.dove.minY < $1.dove.minY }) {
            let h = x.dove.height
            if let i = b.lastIndex(where: { (y, alta) in
                let salto = x.dove.minY - y.dove.maxY
                return salto < alta * 0.9 && salto > -alta * 0.5 && abs(x.dove.minX - y.dove.minX) < alta * 2.2 && h < alta * 1.35 && h > alta * 0.7
            }) {
                b[i].0.testo += " " + x.testo
                b[i].0.dove = b[i].0.dove.union(x.dove)
            } else { b.append((x, h)) }
        }
        return b.map(\.0)
    }

    /// La foto con il testo italiano al posto di quello straniero.
    static func ridipingi(_ i: UIImage, _ blocchi: [(CGRect, String)]) -> UIImage {
        guard let c = i.cgImage else { return i }
        let m = CGSize(width: c.width, height: c.height)
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: m, format: f).image { x in
            UIImage(cgImage: c).draw(in: CGRect(origin: .zero, size: m))
            for (r, t) in blocchi {
                let q = CGRect(x: r.minX * m.width, y: r.minY * m.height, width: r.width * m.width, height: r.height * m.height).insetBy(dx: -m.width * 0.008, dy: -m.height * 0.004)
                let (fondo, scuro) = colore(c, q)
                fondo.setFill()
                UIBezierPath(roundedRect: q, cornerRadius: q.height * 0.06).fill()
                let st = NSMutableParagraphStyle()
                st.lineBreakMode = .byWordWrapping
                var s = q.height * 0.8
                var at: [NSAttributedString.Key: Any] = [:]
                while s > 9 {
                    at = [.font: UIFont.systemFont(ofSize: s, weight: .semibold), .foregroundColor: scuro ? UIColor.white : UIColor(white: 0.1, alpha: 1), .paragraphStyle: st]
                    let b = (t as NSString).boundingRect(with: CGSize(width: q.width - 6, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin], attributes: at, context: nil)
                    if b.height <= q.height { break }
                    s *= 0.94
                }
                (t as NSString).draw(with: q.insetBy(dx: 3, dy: 0), options: [.usesLineFragmentOrigin], attributes: at, context: nil)
            }
        }
    }

    /// Il colore del fondo attorno a una scritta.
    private static func colore(_ c: CGImage, _ q: CGRect) -> (UIColor, Bool) {
        let r = q.intersection(CGRect(x: 0, y: 0, width: c.width, height: c.height))
        guard r.width > 2, r.height > 2, let t = c.cropping(to: r.integral) else { return (.white, false) }
        let n = 24
        var b = [UInt8](repeating: 0, count: n * n * 4)
        b.withUnsafeMutableBytes { p in
            CGContext(data: p.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(),
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(t, in: CGRect(x: 0, y: 0, width: n, height: n))
        }
        // la mediana del bordo: lì di solito non ci sono lettere
        var l: [(Int, Int, Int, Int)] = []
        for y in 0..<n { for x in 0..<n where y < 2 || y > n - 3 || x < 1 || x > n - 2 {
            let i = (y * n + x) * 4
            let (r, g, a) = (Int(b[i]), Int(b[i + 1]), Int(b[i + 2]))
            l.append((r * 3 + g * 6 + a, r, g, a))
        } }
        l.sort { $0.0 < $1.0 }
        let k = l[l.count / 2]
        return (UIColor(red: CGFloat(k.1) / 255, green: CGFloat(k.2) / 255, blue: CGFloat(k.3) / 255, alpha: 1), k.0 < 1150)
    }

    /// Un titolo per il documento: la scritta più grande nella metà alta.
    static func titolo(_ r: [Riga]) -> String? {
        guard let t = r.filter({ $0.dove.midY < 0.5 && $0.testo.count > 3 && $0.testo.rangeOfCharacter(from: .letters) != nil }).max(by: { $0.dove.height < $1.dove.height })?.testo else { return nil }
        let p = t.count > 42 ? String(t.prefix(40)) + "…" : t
        return p == p.uppercased() ? p.lowercased().maiuscola : p.maiuscola
    }

    static func pdf(_ i: UIImage, nome: String) -> URL? { pdf([i], nome: nome) }

    static func pdf(_ fogli: [UIImage], nome: String) -> URL? {
        let a4 = CGRect(x: 0, y: 0, width: 595, height: 842)
        let d = UIGraphicsPDFRenderer(bounds: a4).pdfData { c in
            for i in fogli {
                c.beginPage()
                let k = min((a4.width - 36) / i.size.width, (a4.height - 36) / i.size.height), m = CGSize(width: i.size.width * k, height: i.size.height * k)
                i.draw(in: CGRect(x: (a4.width - m.width) / 2, y: (a4.height - m.height) / 2, width: m.width, height: m.height))
            }
        }
        let pulito = nome.components(separatedBy: CharacterSet.alphanumerics.union(.whitespaces).inverted).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        let u = URL.temporaryDirectory.appendingPathComponent((pulito.isEmpty ? "Documento" : pulito) + ".pdf")
        return (try? d.write(to: u, options: .atomic)) == nil ? nil : u
    }
}
