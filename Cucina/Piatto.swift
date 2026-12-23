import SwiftUI
import UIKit

/// Il piatto di maiolica dell'apertura: gira, crescono i rami, i limoni maturano.
/// Le animazioni le muove il telefono da solo, livello per livello, fino a 120 fotogrammi al secondo.
struct Presentazione: UIViewRepresentable {
    let arrivo: () -> CGRect
    let entra: () -> Void
    let finita: () -> Void

    func makeUIView(context: Context) -> PiattoView {
        let v = PiattoView()
        v.arrivo = arrivo
        v.entra = entra
        v.finita = finita
        return v
    }

    func updateUIView(_ v: PiattoView, context: Context) {}
}

final class PiattoView: UIView {
    var arrivo: () -> CGRect = { .zero }
    var entra: () -> Void = {}
    var finita: () -> Void = {}

    private struct Pezzo: Decodable { var s: String; var x: Double; var y: Double; var r: Double; var c: Double; var k: String; var t: Double }
    private struct Disegno: Decodable { var sprite: [String: [Double]]; var corona: [Pezzo] }

    /// 0,85 = circa cinque secondi e mezzo
    private static let ritmo = 0.85
    private let fondo = UIImageView(image: Immagini.prendi("sfondo-cobalto", "jpg"))
    private let piatto = UIView(), corona = CALayer(), fascia = CALayer(), volto = CALayer(), smalto = CAGradientLayer(), riflesso = CAGradientLayer(), specchio = CALayer(), anello = CAShapeLayer()
    private var pronto = false, partito = false, via = false
    private var foglie: [(CALayer, Pezzo)] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(hex: 0x1E4CA1)
        fondo.contentMode = .scaleAspectFill
        fondo.clipsToBounds = true
        addSubview(fondo)
        addSubview(piatto)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tocca(_:))))
        isAccessibilityElement = true
        accessibilityLabel = "Entra in cucina"
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) { fatalError("non usato") }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 50, !partito else { return }
        partito = true
        fondo.frame = bounds
        monta()
        parti()
    }

    private func monta() {
        let D = min(bounds.width - 26, bounds.height * 0.6), R = D / 2
        piatto.bounds = CGRect(x: 0, y: 0, width: D, height: D)
        piatto.center = CGPoint(x: bounds.midX, y: bounds.midY)
        let tondo = CGPath(ellipseIn: piatto.bounds, transform: nil)
        piatto.layer.shadowPath = tondo
        piatto.layer.shadowColor = UIColor(hex: 0x040C2C).cgColor
        piatto.layer.shadowOpacity = 0.7
        piatto.layer.shadowRadius = 20
        piatto.layer.shadowOffset = CGSize(width: 0, height: 18)
        func strato(_ l: CALayer, _ nome: String) {
            l.frame = piatto.bounds
            l.contents = Immagini.prendi(nome).cgImage
            l.minificationFilter = .trilinear
            piatto.layer.addSublayer(l)
        }
        strato(CALayer(), "piatto-base")
        corona.frame = piatto.bounds
        piatto.layer.addSublayer(corona)
        strato(fascia, "piatto-ring")
        strato(volto, "piatto-tri")

        if let u = Bundle.main.url(forResource: "piatto", withExtension: "json"), let d = try? Data(contentsOf: u), let x = try? JSONDecoder().decode(Disegno.self, from: d) {
            for p in x.corona {
                guard let m = x.sprite[p.s], m.count == 4 else { continue }
                let l = CALayer()
                l.contents = Immagini.prendi("piatto-" + p.s).cgImage
                l.bounds = CGRect(x: 0, y: 0, width: m[2] * R, height: m[3] * R)
                l.anchorPoint = CGPoint(x: m[0] / m[2], y: m[1] / m[3])
                l.position = CGPoint(x: R + p.x * R, y: R + p.y * R)
                l.transform = CATransform3DScale(CATransform3DMakeRotation(p.r * .pi / 180, 0, 0, 1), p.c, p.c, 1)
                l.opacity = p.k == "green" ? 0 : 1
                l.allowsEdgeAntialiasing = true
                corona.addSublayer(l)
                foglie.append((l, p))
            }
        }
        // lo smalto: una luce ferma e un riflesso che passa
        specchio.frame = piatto.bounds
        specchio.cornerRadius = R
        specchio.masksToBounds = true
        smalto.type = .radial
        smalto.frame = piatto.bounds
        smalto.colors = [UIColor(white: 1, alpha: 0.3).cgColor, UIColor(white: 1, alpha: 0).cgColor]
        smalto.startPoint = CGPoint(x: 0.3, y: 0.2)
        smalto.endPoint = CGPoint(x: 0.725, y: 0.625)
        specchio.addSublayer(smalto)
        riflesso.colors = [UIColor(white: 1, alpha: 0).cgColor, UIColor(white: 1, alpha: 0.5).cgColor, UIColor(white: 1, alpha: 0).cgColor]
        riflesso.startPoint = CGPoint(x: 0, y: 0.5)
        riflesso.endPoint = CGPoint(x: 1, y: 0.5)
        riflesso.bounds = CGRect(x: 0, y: 0, width: D * 0.3, height: D * 1.5)
        riflesso.position = CGPoint(x: -D * 0.33, y: R)
        riflesso.setAffineTransform(CGAffineTransform(rotationAngle: 18 * .pi / 180))
        specchio.addSublayer(riflesso)
        piatto.layer.addSublayer(specchio)
        anello.path = CGPath(ellipseIn: piatto.bounds.insetBy(dx: D * 0.285, dy: D * 0.285), transform: nil)
        anello.frame = piatto.bounds
        anello.fillColor = nil
        anello.strokeColor = UIColor(hex: 0xF4C930).cgColor
        anello.lineWidth = 2
        anello.opacity = 0
        piatto.layer.addSublayer(anello)
    }

    private func anima(_ l: CALayer, _ chiave: String, _ v: [Double], _ t: [Double]? = nil, dura: Double, dopo: Double, _ c: (Float, Float, Float, Float)) {
        let a = CAKeyframeAnimation(keyPath: chiave)
        a.values = v
        if let t { a.keyTimes = t.map { NSNumber(value: $0) } }
        a.duration = dura / 1000 / Self.ritmo
        a.beginTime = l.convertTime(CACurrentMediaTime(), from: nil) + dopo / 1000 / Self.ritmo
        a.fillMode = .backwards
        a.timingFunction = CAMediaTimingFunction(controlPoints: c.0, c.1, c.2, c.3)
        a.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        l.add(a, forKey: chiave)
    }

    private func parti() {
        if UIAccessibility.isReduceMotionEnabled { finito(); return }
        for (l, p) in foglie {
            let c = p.c, r = p.r * .pi / 180, g = Double.pi / 180
            switch p.k {
            case "twig":
                anima(l, "transform.scale.x", [0.001, c], dura: 620, dopo: p.t, (0.2, 0.7, 0.2, 1))
            case "leaf":
                anima(l, "transform.scale", [0.001, 1.07 * c, c], [0, 0.72, 1], dura: 820, dopo: p.t, (0.25, 0.8, 0.3, 1))
                anima(l, "transform.rotation.z", [r - 34 * g, r + 4 * g, r], [0, 0.72, 1], dura: 820, dopo: p.t, (0.25, 0.8, 0.3, 1))
            case "flower":
                anima(l, "transform.scale", [0.001, 1.2 * c, c], [0, 0.7, 1], dura: 520, dopo: p.t, (0, 0, 0.58, 1))
                anima(l, "transform.rotation.z", [r - 60 * g, r, r], [0, 0.7, 1], dura: 520, dopo: p.t, (0, 0, 0.58, 1))
            default:
                // cresce verde, poi matura: stessa curva per i due strati sovrapposti
                let matura = p.k == "ripe"
                anima(l, "transform.scale", [0.001, 0.8 * c, 0.82 * c, c], [0, 0.36, 0.52, 1], dura: 1950, dopo: p.t, (0.3, 0.6, 0.3, 1))
                anima(l, "opacity", matura ? [0, 0, 0, 1] : [1, 1, 1, 0], [0, 0.36, 0.52, 1], dura: 1950, dopo: p.t, (0.3, 0.6, 0.3, 1))
            }
        }
        let g = Double.pi / 180
        anima(fascia, "transform.rotation.z", [-230 * g, 0], dura: 4250, dopo: 120, (0.22, 0.62, 0.18, 1))
        anima(volto, "transform.rotation.z", [540 * g, 0], dura: 4250, dopo: 120, (0.3, 0.55, 0.15, 1))
        anima(piatto.layer, "transform.scale", [0.84, 1], dura: 620, dopo: 0, (0.2, 0.8, 0.2, 1))
        anima(piatto.layer, "opacity", [0, 1], dura: 620, dopo: 0, (0.2, 0.8, 0.2, 1))
        let D = Double(piatto.bounds.width)
        anima(riflesso, "position.x", [-D * 0.33, D * 1.41], dura: 900, dopo: 3900, (0.42, 0, 0.58, 1))
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.8 / Self.ritmo) { [weak self] in self?.finito() }
    }

    /// Il piatto è completo: un anello invita a toccarlo.
    private func finito() {
        guard !via else { return }
        pronto = true
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let s = CABasicAnimation(keyPath: "transform.scale"), o = CABasicAnimation(keyPath: "opacity"), g = CAAnimationGroup()
        s.fromValue = 1; s.toValue = 1.16
        o.fromValue = 0.9; o.toValue = 0
        g.animations = [s, o]
        g.duration = 1.7
        g.repeatCount = .infinity
        g.timingFunction = CAMediaTimingFunction(name: .easeOut)
        anello.add(g, forKey: "invito")
    }

    override func accessibilityActivate() -> Bool { vaiDentro(); return true }

    @objc private func tocca(_ g: UITapGestureRecognizer) {
        let p = g.location(in: piatto), R = piatto.bounds.width / 2
        guard pronto, hypot(p.x - R, p.y - R) < R * 1.1 else { return }
        vaiDentro()
    }

    /// Il piatto si rimpicciolisce e va al suo posto, accanto al titolo.
    private func vaiDentro() {
        guard pronto, !via else { return }
        via = true
        Tocco.lieve()
        anello.removeAllAnimations()
        entra()
        let a = arrivo(), dest = a == .zero ? CGRect(x: bounds.maxX - 72, y: safeAreaInsets.top + 24, width: 54, height: 54) : convert(a, from: nil)
        let k = dest.width / max(1, piatto.bounds.width)
        let m = UIViewPropertyAnimator(duration: 0.62, controlPoint1: CGPoint(x: 0.5, y: 0), controlPoint2: CGPoint(x: 0.2, y: 1)) {
            self.piatto.center = CGPoint(x: dest.midX, y: dest.midY)
            self.piatto.transform = CGAffineTransform(scaleX: k, y: k)
            self.fondo.alpha = 0
            self.backgroundColor = .clear
        }
        m.addCompletion { _ in self.finita() }
        m.startAnimation()
    }

    #if DEBUG
    /// Solo per le prove: ferma il tempo a un certo punto.
    func ferma(a s: Double) {
        layer.speed = 0
        layer.timeOffset = layer.convertTime(CACurrentMediaTime(), from: nil) + s
    }
    #endif
}

/// Il limone che vola nella Spesa.
struct Limone: View {
    let volo: Volo
    let arrivato: () -> Void
    @State private var via = false

    private struct Posa { var x: CGFloat; var y: CGFloat; var giro = 0.0; var scala = 0.5 }

    var body: some View {
        let cima = min(volo.da.y, volo.a.y) - 64
        DisegnoLimone().frame(width: 30, height: 30)
            .keyframeAnimator(initialValue: Posa(x: volo.da.x, y: volo.da.y), trigger: via) { v, p in
                v.scaleEffect(p.scala).rotationEffect(.degrees(p.giro)).position(x: p.x, y: p.y)
            } keyframes: { _ in
                KeyframeTrack(\.x) { LinearKeyframe(volo.a.x, duration: 0.68) }
                KeyframeTrack(\.y) {
                    LinearKeyframe(cima, duration: 0.245, timingCurve: .bezier(startControlPoint: UnitPoint(x: 0.2, y: 0.7), endControlPoint: UnitPoint(x: 0.5, y: 1)))
                    LinearKeyframe(volo.a.y, duration: 0.435, timingCurve: .bezier(startControlPoint: UnitPoint(x: 0.5, y: 0), endControlPoint: UnitPoint(x: 0.9, y: 0.6)))
                }
                KeyframeTrack(\.giro) {
                    LinearKeyframe(-150, duration: 0.245)
                    LinearKeyframe(-420, duration: 0.435)
                }
                KeyframeTrack(\.scala) {
                    LinearKeyframe(1.1, duration: 0.245)
                    LinearKeyframe(0.55, duration: 0.435)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task {
                via = true
                try? await Task.sleep(for: .milliseconds(680))
                arrivato()
            }
    }
}

struct DisegnoLimone: View {
    var body: some View {
        ZStack {
            Segno("M7 21c0-8 6-13 14-13 7 0 11 4 12 8l3 3-2 3c-2 7-7 11-14 11-8 0-13-5-13-12z", griglia: 40).fill(Color(hex: 0xF4C930))
            Segno("M7 21c0-8 6-13 14-13 7 0 11 4 12 8l3 3-2 3c-2 7-7 11-14 11-8 0-13-5-13-12z", griglia: 40).stroke(Color(hex: 0xC9950A), lineWidth: 1.2)
            Segno("M13 17c2-3 5-4 8-4", griglia: 40).stroke(Color(hex: 0xFFF3B8), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            Segno("M20 8c2-6 8-7 13-5-2 5-7 7-13 5z", griglia: 40).fill(Color(hex: 0x4F8A4B))
        }
    }
}
