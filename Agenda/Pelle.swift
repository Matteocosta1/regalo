import CoreGraphics
import SwiftUI
import UIKit

/// La pelle della copertina: rilievo (grana, impressione, cuciture, bordi) illuminato da due luci.
/// È disegnata sul telefono, alla misura esatta dello schermo, così è sempre nitida e l'anno si aggiorna da solo.
enum Pelle {
    struct Luce { var x: Float, y: Float, z: Float, forza: Float }

    struct Opzioni {
        var raggio: Float
        var dorso: Bool
        var sinistra = false
        var grana: Float
        var luci: [Luce]
    }

    /// Mappa a tre canali: rosso = impressione, verde = solco della cucitura, blu = filo.
    private static func mappa(_ w: Int, _ h: Int, _ q: CGFloat, _ disegna: (CGContext) -> Void) -> [UInt8] {
        var b = [UInt8](repeating: 0, count: w * h * 4)
        b.withUnsafeMutableBytes { p in
            guard let c = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            c.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
            c.fill(CGRect(x: 0, y: 0, width: w, height: h))
            c.translateBy(x: 0, y: CGFloat(h))
            c.scaleBy(x: q, y: -q)
            c.setBlendMode(.plusLighter)
            c.interpolationQuality = .high
            UIGraphicsPushContext(c)
            disegna(c)
            UIGraphicsPopContext()
        }
        return b
    }

    private static func grigio(_ i: CGImage) -> ([UInt8], Int, Int) {
        let w = i.width, h = i.height
        var b = [UInt8](repeating: 0, count: w * h)
        b.withUnsafeMutableBytes { p in
            CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                      bitmapInfo: CGImageAlphaInfo.none.rawValue)?.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return (b, w, h)
    }

    private static func sfoca(_ a: inout [Float], _ w: Int, _ h: Int, _ r: Int) {
        let n = Float(2 * r + 1)
        var t = [Float](repeating: 0, count: a.count)
        a.withUnsafeMutableBufferPointer { ab in
            t.withUnsafeMutableBufferPointer { tb in
                let A = ab.baseAddress!, T = tb.baseAddress!
                DispatchQueue.concurrentPerform(iterations: h) { y in
                    let o = y * w
                    var s: Float = 0
                    for x in -r...r { s += A[o + max(0, min(w - 1, x))] }
                    for x in 0..<w { T[o + x] = s / n; s += A[o + min(w - 1, x + r + 1)] - A[o + max(0, x - r)] }
                }
                DispatchQueue.concurrentPerform(iterations: w) { x in
                    var s: Float = 0
                    for y in -r...r { s += T[max(0, min(h - 1, y)) * w + x] }
                    for y in 0..<h { A[y * w + x] = s / n; s += T[min(h - 1, y + r + 1) * w + x] - T[max(0, y - r) * w + x] }
                }
            }
        }
    }

    static func dipingi(_ misura: CGSize, _ q: CGFloat, grana g: CGImage, _ o: Opzioni, _ disegna: (CGContext) -> Void) -> UIImage? {
        let w = Int((misura.width * q).rounded()), h = Int((misura.height * q).rounded())
        guard w > 8, h > 8 else { return nil }
        let (gb, gw, gh) = grigio(g)
        let m = mappa(w, h, q, disegna)
        let n = w * h
        var P = [Float](repeating: 0, count: n)
        for i in 0..<n { P[i] = Float(m[i * 4]) / 255 }
        let segno = P
        sfoca(&P, w, h, max(1, Int((q * 0.7).rounded())))
        let Q = Float(q), cw = Float(misura.width), ch = Float(misura.height), R = o.raggio, passo = 1 / (Q * 0.62)
        var H = [Float](repeating: 0, count: n)
        var fuori = [UInt8](repeating: 0, count: n)
        var D = [UInt8](repeating: 255, count: n * 4)
        P.withUnsafeBufferPointer { Pp in m.withUnsafeBufferPointer { mp in gb.withUnsafeBufferPointer { gp in segno.withUnsafeBufferPointer { sp in
            H.withUnsafeMutableBufferPointer { Hp in fuori.withUnsafeMutableBufferPointer { fp in D.withUnsafeMutableBufferPointer { Dp in
                let HH = Hp.baseAddress!, FF = fp.baseAddress!, DD = Dp.baseAddress!
                DispatchQueue.concurrentPerform(iterations: h) { y in
                    let Y = Float(y) / Q, dy = abs(Y - ch / 2) - ch / 2 + R
                    // la grana si ripete, ingrandita e sfumata
                    let gy = (Float(y) * passo).truncatingRemainder(dividingBy: Float(gh)), gy0 = Int(gy), fy = gy - Float(gy0), gy1 = (gy0 + 1) % gh
                    var i = y * w
                    for x in 0..<w {
                        let X = Float(x) / Q
                        let dx = o.sinistra ? R - X : X - cw + R
                        let ax = max(dx, 0), ay = max(dy, 0)
                        let d = -((ax * ax + ay * ay).squareRoot() + min(max(dx, dy), 0) - R)
                        var e: Float = 0
                        if d < 0 { FF[i] = 1 }
                        if d < 13 { let k = 1 - max(0, d) / 13; e -= k * k * 7 }
                        if o.dorso {
                            if X < 30 { let k = 1 - X / 30; e -= k * k * 11 }
                            let j = (X - 37) / 4.2
                            if abs(j) < 4 { e -= 2.6 * exp(-j * j) }
                        }
                        let gx = (Float(x) * passo).truncatingRemainder(dividingBy: Float(gw)), gx0 = Int(gx), fx = gx - Float(gx0), gx1 = (gx0 + 1) % gw
                        let g0 = Float(gp[gy0 * gw + gx0]) * (1 - fx) + Float(gp[gy0 * gw + gx1]) * fx
                        let g1 = Float(gp[gy1 * gw + gx0]) * (1 - fx) + Float(gp[gy1 * gw + gx1]) * fx
                        let gr = (g0 * (1 - fy) + g1 * fy) / 255
                        let premuto: Float = Pp[i]
                        let base: Float = gr * o.grana * (1 - 0.65 * premuto) - premuto * 2.3
                        let solco: Float = Float(mp[i * 4 + 1]) * 1.7, filo: Float = Float(mp[i * 4 + 2]) * 2.1
                        HH[i] = (base + (filo - solco) / 255 + e) * Q
                        i += 1
                    }
                }
                DispatchQueue.concurrentPerform(iterations: h) { y in
                    let u = y > 0 ? w : 0, v = y < h - 1 ? w : 0
                    var i = y * w
                    for x in 0..<w {
                        let nx0 = (HH[i - (x > 0 ? 1 : 0)] - HH[i + (x < w - 1 ? 1 : 0)]) * 0.5, ny0 = (HH[i - u] - HH[i + v]) * 0.5
                        let il = 1 / (nx0 * nx0 + ny0 * ny0 + 1).squareRoot(), nx = nx0 * il, ny = ny0 * il
                        var c: Float = 0.006
                        for L in o.luci {
                            var lx = L.x * Float(w) - Float(x), ly = L.y * Float(h) - Float(y), lz = L.z * Float(w)
                            let k = 1 / (lx * lx + ly * ly + lz * lz).squareRoot()
                            lx *= k; ly *= k; lz *= k
                            let df = max(0, nx * lx + ny * ly + il * lz), hz = lz + 1, hk = 1 / (lx * lx + ly * ly + hz * hz).squareRoot()
                            var s = max(0, (nx * lx + ny * ly + il * hz) * hk)
                            s *= s; s *= s; s *= s; s *= s
                            let s16 = s
                            s *= s; s *= s
                            c += L.forza * (df * 0.026 + s16 * 0.085 + s * 0.34)
                        }
                        c *= 1 - 0.42 * sp[i]
                        if mp[i * 4 + 2] > 90 { c = c * 0.9 + 0.045 }
                        c = 1 - exp(-c * 1.7)
                        if FF[i] == 1 { c *= 0.15 }
                        let V = 255 * pow(max(0, c), 0.86), p = i * 4
                        DD[p] = UInt8(min(255, V * 0.985)); DD[p + 1] = UInt8(min(255, V * 0.98)); DD[p + 2] = UInt8(min(255, V))
                        i += 1
                    }
                }
            } } }
        } } } }
        guard let pr = CGDataProvider(data: Data(D) as CFData),
              let im = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                               bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: pr, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        return UIImage(cgImage: im, scale: q, orientation: .up)
    }

    private static func cuci(_ c: CGContext, _ p: CGPath) {
        c.setLineCap(.round)
        c.setLineDash(phase: 0, lengths: [])
        c.setStrokeColor(CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1))
        c.setLineWidth(4.5)
        c.addPath(p)
        c.strokePath()
        c.setStrokeColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
        c.setLineWidth(2.3)
        c.setLineDash(phase: 0, lengths: [6.5, 5])
        c.addPath(p)
        c.strokePath()
        c.setLineDash(phase: 0, lengths: [])
    }

    /// L'anno in copertina: a dicembre l'agenda è già quella dell'anno nuovo.
    static var anno: Int {
        let c = Giorno.calendario.dateComponents([.year, .month], from: Date())
        return (c.year ?? 2027) + (c.month == 12 ? 1 : 0)
    }

    struct Copertina: @unchecked Sendable { var pelle: UIImage; var cinghia: UIImage }

    /// La stessa pelle, già dipinta e più leggera: si vede subito, finché non è pronta quella a piena risoluzione.
    @MainActor private static var pronta: Copertina?
    @MainActor static func attesa(_ m: CGSize) -> Copertina? {
        guard anno == 2027, m.height > 0, abs(m.width / m.height - 402 / 874) < 0.02 else { return nil }
        if pronta == nil { pronta = Copertina(pelle: Immagini.prendi("copertina-2027", "jpg"), cinghia: Immagini.prendi("cinghia-2027", "png")) }
        return pronta
    }

    /// Copertina e cinghia per questo schermo. La prima volta si dipingono, poi si rileggono.
    nonisolated static func copertina(_ m: CGSize, scala: CGFloat) async -> Copertina? {
        let anno = Pelle.anno
        let base = URL.cachesDirectory.appendingPathComponent("pelle3-\(Int(m.width))x\(Int(m.height))@\(Int(scala))-\(anno)")
        let f1 = base.appendingPathExtension("1.heic"), f2 = base.appendingPathExtension("2.heic")
        func leggi(_ u: URL) -> UIImage? {
            guard let d = try? Data(contentsOf: u), let i = UIImage(data: d, scale: scala) else { return nil }
            return i.preparingForDisplay()
        }
        if let a = leggi(f1), let b = leggi(f2) { return Copertina(pelle: a, cinghia: b) }
        guard let gu = Bundle.main.url(forResource: "pelle-grana", withExtension: "jpg"), let grana = (try? Data(contentsOf: gu)).flatMap({ UIImage(data: $0)?.cgImage }),
              let lu = Bundle.main.url(forResource: "logo-rilievo", withExtension: "png"), let logo = (try? Data(contentsOf: lu)).flatMap({ UIImage(data: $0)?.cgImage }) else { return nil }
        let cw = m.width, ch = m.height
        let pelle = dipingi(m, scala, grana: grana, Opzioni(raggio: 42, dorso: true, grana: 0.66, luci: [Luce(x: 0.34, y: 0.3, z: 0.62, forza: 1.15), Luce(x: 0.8, y: 0.74, z: 0.42, forza: 0.6)])) { c in
            let cx = cw * 0.5 + 8, lw = min(cw * 0.62, 280), lh = lw * CGFloat(logo.height) / CGFloat(logo.width), ly = ch * 0.19
            // il logo: solo il canale rosso
            c.saveGState()
            c.translateBy(x: cx - lw / 2, y: ly + lh)
            c.scaleBy(x: 1, y: -1)
            let r = CGRect(x: 0, y: 0, width: lw, height: lh)
            if let maschera = maschera(logo) {
                c.clip(to: r, mask: maschera)
                c.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
                c.fill(r)
            }
            c.restoreGState()
            let corpo = (cw * 0.145).rounded()
            let font = UIFont(name: "BarlowCondensed-ExtraBoldItalic", size: corpo) ?? .italicSystemFont(ofSize: corpo)
            let t = "\(anno)" as NSString, at: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor(red: 1, green: 0, blue: 0, alpha: 1)]
            let tm = t.size(withAttributes: at)
            t.draw(at: CGPoint(x: cx - 2 - tm.width / 2, y: ly + lh + ch * 0.03), withAttributes: at)
            let s: CGFloat = 15, rr: CGFloat = 30, p = CGMutablePath()
            p.move(to: CGPoint(x: 46, y: s))
            p.addArc(tangent1End: CGPoint(x: cw - s, y: s), tangent2End: CGPoint(x: cw - s, y: s + rr), radius: rr)
            p.addArc(tangent1End: CGPoint(x: cw - s, y: ch - s), tangent2End: CGPoint(x: cw - s - rr, y: ch - s), radius: rr)
            p.addLine(to: CGPoint(x: 46, y: ch - s))
            cuci(c, p)
        }
        let sm = CGSize(width: (cw * 0.43).rounded(), height: 64), sh = sm.height
        let striscia = dipingi(sm, scala, grana: grana, Opzioni(raggio: Float(sh / 2), dorso: false, sinistra: true, grana: 0.62, luci: [Luce(x: 0.25, y: -0.6, z: 0.9, forza: 1.1)])) { c in
            let s: CGFloat = 8, r = sh / 2 - s, p = CGMutablePath()
            p.move(to: CGPoint(x: sm.width, y: s))
            p.addLine(to: CGPoint(x: s + r, y: s))
            p.addArc(center: CGPoint(x: s + r, y: sh / 2), radius: r, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: true)
            p.addLine(to: CGPoint(x: sm.width, y: sh - s))
            cuci(c, p)
        }
        guard let pelle, let intera = striscia else { return nil }
        let f = UIGraphicsImageRendererFormat()
        f.scale = scala
        f.opaque = false
        f.preferredRange = .standard
        let cinghia = UIGraphicsImageRenderer(size: sm, format: f).image { _ in
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: sm), byRoundingCorners: [.topLeft, .bottomLeft], cornerRadii: CGSize(width: sh / 2, height: sh / 2)).addClip()
            intera.draw(in: CGRect(origin: .zero, size: sm))
        }
        if let a = pelle.heicData(), let b = cinghia.heicData() {
            try? a.write(to: f1, options: .atomic)
            try? b.write(to: f2, options: .atomic)
        }
        return Copertina(pelle: pelle, cinghia: cinghia)
    }

    /// Il logo in grigio diventa una maschera: chiaro = impresso.
    private static func maschera(_ i: CGImage) -> CGImage? {
        guard let c = CGContext(data: nil, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width, space: CGColorSpaceCreateDeviceGray(),
                                bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        c.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
        return c.makeImage()
    }
}
