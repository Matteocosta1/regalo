import SwiftUI
import UIKit

// Colori, caratteri e segni grafici usati da tutte e due le app.

extension Color {
    init(hex: UInt32, _ alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255,
                  blue: Double(hex & 255) / 255, opacity: alpha)
    }
}

extension UIColor {
    convenience init(hex: UInt32, _ alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
                  blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
}

/// Immagini dell'app: caricate una volta sola e tenute pronte.
@MainActor
enum Immagini {
    private static var cassetto: [String: UIImage] = [:]

    static func prendi(_ nome: String, _ tipo: String = "webp", scala: CGFloat = 1) -> UIImage {
        let chiave = nome + "." + tipo
        if let i = cassetto[chiave] { return i }
        guard let u = Bundle.main.url(forResource: nome, withExtension: tipo),
              let d = try? Data(contentsOf: u), let i = UIImage(data: d, scale: scala) else { return UIImage() }
        let pronta = i.preparingForDisplay() ?? i
        cassetto[chiave] = pronta
        return pronta
    }
}

// MARK: - Icone: gli stessi tracciati del disegno approvato

/// Legge un tracciato SVG (comandi M L H V C S Q T A Z, assoluti e relativi).
struct TracciatoSVG {
    static func leggi(_ d: String) -> Path {
        var p = Path()
        let s = Array(d.utf8)
        var i = 0
        var punto = CGPoint.zero, inizio = CGPoint.zero, controllo = CGPoint.zero
        var prima: UInt8 = 0

        func salta() { while i < s.count, s[i] == 32 || s[i] == 44 || s[i] == 10 { i += 1 } }
        func numero() -> CGFloat {
            salta()
            let da = i
            if i < s.count, s[i] == 45 || s[i] == 43 { i += 1 }
            var virgola = false
            while i < s.count {
                if s[i] >= 48, s[i] <= 57 { i += 1 } else if s[i] == 46, !virgola { virgola = true; i += 1 } else { break }
            }
            return CGFloat(Double(String(decoding: s[da..<i], as: UTF8.self)) ?? 0)
        }
        func altri() -> Bool {
            salta()
            guard i < s.count else { return false }
            return (s[i] >= 48 && s[i] <= 57) || s[i] == 45 || s[i] == 46 || s[i] == 43
        }

        while true {
            salta()
            guard i < s.count else { break }
            var c = s[i]
            i += 1
            let rel = c >= 97
            let k = rel ? c - 32 : c
            if k == 90 { p.closeSubpath(); punto = inizio; prima = k; continue }
            repeat {
                let o = rel ? punto : .zero
                switch k {
                case 77: // M
                    let q = CGPoint(x: o.x + numero(), y: o.y + numero())
                    if c == 0 { p.addLine(to: q) } else { p.move(to: q); inizio = q }
                    punto = q
                case 76: // L
                    punto = CGPoint(x: o.x + numero(), y: o.y + numero())
                    p.addLine(to: punto)
                case 72: // H
                    punto.x = o.x + numero()
                    p.addLine(to: punto)
                case 86: // V
                    punto.y = o.y + numero()
                    p.addLine(to: punto)
                case 67: // C
                    let a = CGPoint(x: o.x + numero(), y: o.y + numero()), b = CGPoint(x: o.x + numero(), y: o.y + numero())
                    punto = CGPoint(x: o.x + numero(), y: o.y + numero())
                    p.addCurve(to: punto, control1: a, control2: b)
                    controllo = b
                case 83: // S
                    let a = prima == 67 || prima == 83 ? CGPoint(x: 2 * punto.x - controllo.x, y: 2 * punto.y - controllo.y) : punto
                    let b = CGPoint(x: o.x + numero(), y: o.y + numero())
                    punto = CGPoint(x: o.x + numero(), y: o.y + numero())
                    p.addCurve(to: punto, control1: a, control2: b)
                    controllo = b
                case 81: // Q
                    let a = CGPoint(x: o.x + numero(), y: o.y + numero())
                    punto = CGPoint(x: o.x + numero(), y: o.y + numero())
                    p.addQuadCurve(to: punto, control: a)
                    controllo = a
                case 84: // T
                    let a = prima == 81 || prima == 84 ? CGPoint(x: 2 * punto.x - controllo.x, y: 2 * punto.y - controllo.y) : punto
                    punto = CGPoint(x: o.x + numero(), y: o.y + numero())
                    p.addQuadCurve(to: punto, control: a)
                    controllo = a
                case 65: // A
                    let rx = numero(), ry = numero(), giro = numero(), grande = numero() != 0, senso = numero() != 0
                    let a = CGPoint(x: o.x + numero(), y: o.y + numero())
                    arco(&p, da: punto, a: a, rx: rx, ry: ry, giro: giro * .pi / 180, grande: grande, senso: senso)
                    punto = a
                default:
                    return p
                }
                prima = k
                c = 0
            } while altri()
        }
        return p
    }

    private static func arco(_ p: inout Path, da: CGPoint, a: CGPoint, rx rx0: CGFloat, ry ry0: CGFloat, giro: CGFloat, grande: Bool, senso: Bool) {
        var rx = abs(rx0), ry = abs(ry0)
        guard rx > 0, ry > 0, da != a else { p.addLine(to: a); return }
        let co = cos(giro), se = sin(giro)
        let dx = (da.x - a.x) / 2, dy = (da.y - a.y) / 2
        let x1 = co * dx + se * dy, y1 = -se * dx + co * dy
        let l = x1 * x1 / (rx * rx) + y1 * y1 / (ry * ry)
        if l > 1 { rx *= l.squareRoot(); ry *= l.squareRoot() }
        let n = max(0, rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1)
        let m = rx * rx * y1 * y1 + ry * ry * x1 * x1
        let q = (grande == senso ? -1 : 1) * (m > 0 ? (n / m).squareRoot() : 0)
        let cx1 = q * rx * y1 / ry, cy1 = -q * ry * x1 / rx
        let cx = co * cx1 - se * cy1 + (da.x + a.x) / 2, cy = se * cx1 + co * cy1 + (da.y + a.y) / 2
        let t1 = atan2((y1 - cy1) / ry, (x1 - cx1) / rx)
        var dt = atan2((-y1 - cy1) / ry, (-x1 - cx1) / rx) - t1
        if senso, dt < 0 { dt += 2 * .pi }
        if !senso, dt > 0 { dt -= 2 * .pi }
        let pezzi = max(1, Int((abs(dt) / (.pi / 2)).rounded(.up)))
        let passo = dt / CGFloat(pezzi), k = 4 / 3 * tan(passo / 4)
        func pt(_ t: CGFloat) -> CGPoint { CGPoint(x: cx + rx * cos(t) * co - ry * sin(t) * se, y: cy + rx * cos(t) * se + ry * sin(t) * co) }
        func dv(_ t: CGFloat) -> CGPoint { CGPoint(x: -rx * sin(t) * co - ry * cos(t) * se, y: -rx * sin(t) * se + ry * cos(t) * co) }
        for j in 0..<pezzi {
            let u = t1 + CGFloat(j) * passo, v = u + passo
            let A = pt(u), B = pt(v), da1 = dv(u), db = dv(v)
            p.addCurve(to: B, control1: CGPoint(x: A.x + k * da1.x, y: A.y + k * da1.y), control2: CGPoint(x: B.x - k * db.x, y: B.y - k * db.y))
        }
    }
}

/// Un tracciato disegnato in una griglia di 24×24.
struct Segno: Shape {
    let tracciato: Path
    var griglia: CGFloat = 24

    init(_ d: String, griglia: CGFloat = 24) {
        tracciato = Segno.leggi(d)
        self.griglia = griglia
    }

    func path(in r: CGRect) -> Path {
        let k = min(r.width, r.height) / griglia
        return tracciato.applying(CGAffineTransform(translationX: r.midX - griglia * k / 2, y: r.midY - griglia * k / 2).scaledBy(x: k, y: k))
    }

    private static let chiave = NSLock()
    nonisolated(unsafe) private static var pronti: [String: Path] = [:]
    private static func leggi(_ d: String) -> Path {
        chiave.lock()
        defer { chiave.unlock() }
        if let p = pronti[d] { return p }
        let p = TracciatoSVG.leggi(d)
        pronti[d] = p
        return p
    }

    static func cerchio(_ x: Double, _ y: Double, _ r: Double) -> String { "M\(x - r) \(y)a\(r) \(r) 0 1 0 \(2 * r) 0a\(r) \(r) 0 1 0 \(-2 * r) 0z" }
    static func rett(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> String {
        "M\(x + r) \(y)h\(w - 2 * r)a\(r) \(r) 0 0 1 \(r) \(r)v\(h - 2 * r)a\(r) \(r) 0 0 1 \(-r) \(r)h\(2 * r - w)a\(r) \(r) 0 0 1 \(-r) \(-r)v\(2 * r - h)a\(r) \(r) 0 0 1 \(r) \(-r)z"
    }
}

struct Icona: View {
    let d: String
    var lato: CGFloat = 23
    var spessore: CGFloat = 1.7

    init(_ d: String, _ lato: CGFloat = 23, _ spessore: CGFloat = 1.7) {
        self.d = d
        self.lato = lato
        self.spessore = spessore
    }

    var body: some View {
        Segno(d).stroke(style: StrokeStyle(lineWidth: spessore * lato / 24, lineCap: .round, lineJoin: .round)).frame(width: lato, height: lato)
    }
}

enum Dis {
    static let microfono = Segno.rett(9, 3, 6, 11, 3) + "M6 11a6 6 0 0 0 12 0M12 17v4"
    static let penna = "M4 20l1-4L16 5l3 3L8 19zM14 7l3 3"
    static let macchina = "M4 8h3l2-3h6l2 3h3v11H4z" + Segno.cerchio(12, 13, 3.5)
    static let evidenzia = "M9 14l7-9 4 3-7 9zM9 14l-2 4 6-1M4 21h9"
    static let gomma = "M8 19l-4-4 9-10 6 6-7 8zM9 10l6 6M12 19h8"
    static let tastiera = Segno.rett(3, 6, 18, 12, 2) + "M7 10h.01M11 10h.01M15 10h.01M8 14h8"
    static let annulla = "M9 7L4 12l5 5M4 12h10a5 5 0 0 1 0 10h-2"
    static let cestino = "M5 7h14M10 7V4h4v3M7 7l1 13h8l1-13"
    static let piu = "M12 5v14M5 12h14"
    static let condividi = "M12 15V3.5M8 7l4-3.8L16 7M7 11H5.5v9.5h13V11H17"
    static let ingrandisci = "M14 4h6v6M20 4l-7 7M10 20H4v-6M4 20l7-7"
    static let guida = "M5 4h11a3 3 0 0 1 3 3v13H8a3 3 0 0 1-3-3zM5 17a3 3 0 0 1 3-3h11M9 8h6"
    static let regolaLinee = "M4 7h10M18 7h2M4 12h4M12 12h8M4 17h12"
}

/// Si preme e si restringe appena, come nel disegno.
struct Premi: ButtonStyle {
    var scala: CGFloat = 0.97
    func makeBody(configuration c: Configuration) -> some View {
        c.label.contentShape(Rectangle()).scaleEffect(c.isPressed ? scala : 1).animation(.easeOut(duration: 0.14), value: c.isPressed)
    }
}
