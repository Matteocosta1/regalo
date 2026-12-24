import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

// SFOGLIO: un solo motore per tutti i libri.
// Il foglio è diviso in strisce: si curva come carta e segue il dito fino a 120 fotogrammi al secondo.
// Durante il gesto cambiano solo posizione e ombre di livelli già pronti: le pagine sono disegnate prima del tocco.

/// Cosa sa fare un libro: quali pagine ha, come si disegnano, cosa succede quando si gira.
struct RegoleLibro {
    var corrente: () -> String
    var imposta: (String) -> Void
    var passo: (String, Int) -> String?
    var ordine: (String, String) -> Int
    /// chiave, misura, true = pagina viva (false = fotografia per lo sfoglio)
    var pagina: (String, CGSize, Bool) -> AnyView
    var retro: (CGSize) -> AnyView
    var rigida: (String) -> Bool = { _ in false }
    var retroRigido: ((CGSize) -> AnyView)?
    var girata: (String, Int) -> Void = { _, _ in }
    var atterrata: (String) -> Void = { _ in }
    var misurata: (CGSize) -> Void = { _ in }
    /// true = quel tocco non sfoglia (per esempio mentre si scrive)
    var salta: (UITouch) -> Bool = { _ in false }
    /// Bordo fra pagina e copertina
    var bordo: CGFloat = 0
    var raggio: CGFloat = 13
    var prospettiva: CGFloat = 1900
}

/// Telecomando del libro, per girare pagina da un pulsante.
@MainActor
final class GuidaLibro {
    fileprivate weak var libro: LibroController?
    func vai(_ k: String, verso: Int? = nil) { libro?.vai(k, verso: verso) }
    func accenno() { libro?.accenno() }
    func rinfresca() { libro?.rinfresca() }
    func copri(_ v: UIView?) { libro?.copri(v) }
    func scaduta(_ k: String) { libro?.scaduta(k) }
    func aspetta() { libro?.aspetta() }
    var misura: CGSize { libro?.view.bounds.size ?? .zero }
    var sta: Bool { libro?.giro == nil }
    /// Per i pulsanti che stanno sulle pagine: se il dito che li ha toccati sta sfogliando, non devono scattare.
    func seFermo(_ f: () -> Void) { if sta { f() } }
    #if DEBUG
    func posa(_ p: CGFloat, verso: Int = 1) { libro?.posaFissa(p, verso: verso) }
    #endif
}

struct Libro: UIViewControllerRepresentable {
    let regole: RegoleLibro
    let guida: GuidaLibro
    /// Cambia quando cambia il contenuto delle pagine
    let versione: Int
    var attivo = true

    func makeUIViewController(context: Context) -> LibroController {
        let c = LibroController(regole)
        guida.libro = c
        c.versione = versione
        c.attivo = attivo
        return c
    }

    func updateUIViewController(_ c: LibroController, context: Context) {
        c.regole = regole
        guida.libro = c
        c.attivo = attivo
        c.aggiorna(versione)
    }
}

/// Riconosce lo sfoglio: aggancio su tutta la pagina, parte dopo 5 punti.
final class GestoSfoglio: UIGestureRecognizer {
    var salta: (UITouch) -> Bool = { _ in false }
    var inizia: (Int) -> Bool = { _ in true }
    var muove: (CGFloat) -> Void = { _ in }
    var finisce: (CGFloat, Bool) -> Void = { _, _ in }
    /// Un dito si è posato; e si è mosso, ma non di lato (sta scorrendo la pagina).
    var posato: () -> Void = {}
    var altrove: () -> Void = {}
    /// Quanti punti servono per partire, e quanto il gesto deve essere orizzontale
    var soglia: CGFloat = 5
    var rapporto: CGFloat = 0.6
    var tolleranza: CGFloat = 24
    private weak var dito: UITouch?
    private var da = CGPoint.zero
    private var via: CGFloat = 0
    private var storia: [(TimeInterval, CGFloat)] = []

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard dito == nil, let t = touches.first else {
            touches.forEach { ignore($0, for: event) }
            return
        }
        if salta(t) { state = .failed; return }
        dito = t
        da = t.location(in: view?.window)
        storia = []
        posato()
        Tocco.prepara()
    }

    /// Sfogliare vince su tutto quello che sta sulla pagina: senza, un dito che parte sopra un pulsante non sfogliava.
    override func canBePrevented(by altro: UIGestureRecognizer) -> Bool {
        false
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let t = dito, touches.contains(t) else { return }
        let p = t.location(in: view?.window)
        let nuovo = state == .possible
        if nuovo {
            let dx = p.x - da.x, dy = p.y - da.y
            guard abs(dx) >= soglia, abs(dx) >= abs(dy) * rapporto else {
                if abs(dy) > tolleranza { altrove(); state = .failed }
                return
            }
            guard inizia(dx < 0 ? 1 : -1) else { state = .failed; return }
            #if DEBUG
            Prova.nota("gesto parte dx \(Int(dx)) dy \(Int(dy)) delegato \(delegate.map { String(describing: type(of: $0)) } ?? "nessuno")")
            #endif
            via = da.x + (dx < 0 ? -soglia : soglia)
        }
        for c in event.coalescedTouches(for: t) ?? [t] { storia.append((c.timestamp, c.location(in: view?.window).x)) }
        while storia.count > 2, t.timestamp - storia[0].0 > 0.08 { storia.removeFirst() }
        muove(p.x - via)
        state = nuovo ? .began : .changed
    }

    private func chiudi(_ touches: Set<UITouch>, annullato: Bool) {
        guard let t = dito, touches.contains(t) else { return }
        #if DEBUG
        Prova.nota("gesto finisce stato \(state.rawValue) annullato \(annullato)")
        #endif
        guard state == .began || state == .changed else { state = .failed; return }
        let x = t.location(in: view?.window).x
        var v: CGFloat = 0
        if let a = storia.first, t.timestamp - a.0 > 0.004 { v = (x - a.1) / CGFloat(t.timestamp - a.0) }
        finisce(v, annullato)
        state = annullato ? .cancelled : .ended
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { chiudi(touches, annullato: false) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { chiudi(touches, annullato: true) }
    override func reset() { dito = nil; storia = [] }
}

/// Fa scattare un'azione a ogni fotogramma, alla massima frequenza dello schermo.
@MainActor
final class Battito: NSObject {
    private var link: CADisplayLink?
    private var passo: ((CFTimeInterval) -> Bool)?
    private var ultimo: CFTimeInterval = 0
    var vivo: Bool { link != nil }

    /// `passo` riceve i secondi trascorsi e torna false quando ha finito.
    func parti(_ passo: @escaping (CFTimeInterval) -> Bool) {
        ferma()
        self.passo = passo
        ultimo = CACurrentMediaTime()
        let l = CADisplayLink(target: self, selector: #selector(batti(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
    }

    func ferma() {
        link?.invalidate()
        link = nil
        passo = nil
    }

    @objc private func batti(_ l: CADisplayLink) {
        let ora = l.targetTimestamp
        let dt = min(0.034, max(0, ora - ultimo))
        ultimo = ora
        if let p = passo, !p(dt) { if self.link === l { ferma() } }
    }
}

final class LibroController: UIViewController {
    static let strisce = 14
    static let curva: CGFloat = 88

    struct Giro {
        var verso: Int
        var a: String?
        var p: CGFloat
        var v: CGFloat = 0
        var meta: CGFloat?
        var fatto = false
        var massimo: CGFloat = 1
        var rigido = false
        var tenuto = true
    }

    var regole: RegoleLibro
    var versione = 0
    var attivo = true { didSet { if attivo != oldValue { attivo ? prepara() : svuota() } } }
    private(set) var giro: Giro?

    private var misura = CGSize.zero
    private var foto: [String: CGImage] = [:]
    private var retroFoto: CGImage?
    private var retroRigidoFoto: CGImage?
    private var viva: UIHostingController<AnyView>!
    private var vivaChiave: String?
    private let sotto = UIView()
    private let ombra = UIView()
    private let sfumo = CAGradientLayer()
    private let scena = UIView()
    private let foglio = CATransformLayer()
    private var pezzi: [Striscia] = []
    private var sopra: UIView?
    private let battito = Battito()
    private let gesto = GestoSfoglio()
    private var coda: [String] = []
    private var attesa = 0

    private struct Striscia {
        let nodo = CATransformLayer(), fronte = CALayer(), dietro = CALayer(), s1 = CALayer(), s2 = CALayer()
        var x: CGFloat = 0
    }

    init(_ r: RegoleLibro) {
        regole = r
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("non usato") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.clipsToBounds = false
        sotto.isUserInteractionEnabled = false
        sotto.isHidden = true
        view.addSubview(sotto)

        viva = UIHostingController(rootView: AnyView(Color.clear))
        viva.safeAreaRegions = []
        viva.view.backgroundColor = .clear
        addChild(viva)
        view.addSubview(viva.view)
        viva.didMove(toParent: self)

        sfumo.colors = [UIColor(hex: 0x10183A, 0.5).cgColor, UIColor(hex: 0x10183A, 0.12).cgColor, UIColor(hex: 0x10183A, 0).cgColor]
        sfumo.locations = [0, 0.7, 1]
        sfumo.startPoint = CGPoint(x: 0, y: 0.5)
        sfumo.endPoint = CGPoint(x: 1, y: 0.5)
        ombra.layer.addSublayer(sfumo)
        ombra.isUserInteractionEnabled = false
        ombra.alpha = 0
        view.addSubview(ombra)

        scena.isUserInteractionEnabled = false
        scena.isHidden = true
        scena.layer.addSublayer(foglio)
        view.addSubview(scena)
        let marrone = UIColor(hex: 0x3B2A10).cgColor
        for i in 0..<Self.strisce {
            let s = Striscia()
            s.nodo.anchorPoint = CGPoint(x: 0, y: 0.5)
            for l in [s.fronte, s.dietro] {
                l.isDoubleSided = false
                l.contentsGravity = .resize
                s.nodo.addSublayer(l)
            }
            s.dietro.transform = CATransform3DMakeRotation(.pi, 0, 1, 0)
            for l in [s.s1, s.s2] { l.backgroundColor = marrone; l.opacity = 0 }
            s.fronte.addSublayer(s.s1)
            s.dietro.addSublayer(s.s2)
            if i == Self.strisce - 1 {
                s.s1.maskedCorners = [.layerMaxXMinYCorner, .layerMaxXMaxYCorner]
                s.s2.maskedCorners = [.layerMinXMinYCorner, .layerMinXMaxYCorner]
            }
            foglio.addSublayer(s.nodo)
            pezzi.append(s)
        }

        gesto.salta = { [weak self] t in self?.regole.salta(t) ?? true }
        gesto.inizia = { [weak self] d in self?.agganciato(d) ?? false }
        gesto.muove = { [weak self] dx in self?.trascina(dx) }
        gesto.finisce = { [weak self] v, no in self?.lascia(v, annullato: no) }
        view.addGestureRecognizer(gesto)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let m = view.bounds.size
        guard m.width > 40, m.height > 40, m != misura else { return }
        misura = m
        if giro != nil { ferma() }
        senzaAnimazione {
            for v in [sotto, viva.view!, ombra, scena] { v.frame = CGRect(origin: .zero, size: m) }
            var pr = CATransform3DIdentity
            pr.m34 = -1 / regole.prospettiva
            let su = CATransform3DMakeTranslation(0, m.height * 0.05, 0), giu = CATransform3DMakeTranslation(0, -m.height * 0.05, 0)
            scena.layer.sublayerTransform = CATransform3DConcat(CATransform3DConcat(su, pr), giu)
            foglio.frame = CGRect(origin: .zero, size: m)
            taglia(rigido: false)
        }
        foto = [:]
        retroFoto = nil
        retroRigidoFoto = nil
        DispatchQueue.main.async { [weak self] in self?.regole.misurata(m) }
        mostraViva()
        prepara()
    }

    private func senzaAnimazione(_ f: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        f()
        CATransaction.commit()
    }

    /// Misure delle strisce: il fronte copre tutta la pagina, il retro e le ombre rispettano il bordo.
    private func taglia(rigido: Bool) {
        let W = misura.width, H = misura.height, n = Self.strisce
        let sc = view.traitCollection.displayScale > 0 ? view.traitCollection.displayScale : 3
        let sw = (W / CGFloat(n) * sc).rounded(.down) / sc
        let b = rigido ? 0 : regole.bordo
        for i in 0..<n {
            let ultima = i == n - 1, x = CGFloat(i) * sw, w = ultima ? W - x : sw + 1 / sc
            pezzi[i].x = x
            let s = pezzi[i]
            s.nodo.bounds = CGRect(x: 0, y: 0, width: w, height: H)
            s.nodo.position = CGPoint(x: 0, y: H / 2)
            s.fronte.frame = CGRect(x: 0, y: 0, width: w, height: H)
            s.fronte.contentsRect = CGRect(x: x / W, y: 0, width: w / W, height: 1)
            s.dietro.transform = CATransform3DIdentity
            s.dietro.frame = CGRect(x: 0, y: 0, width: w, height: H)
            s.dietro.transform = CATransform3DMakeRotation(.pi, 0, 1, 0)
            s.dietro.contentsRect = CGRect(x: (W - x - w) / W, y: 0, width: w / W, height: 1)
            s.s1.frame = CGRect(x: 0, y: b, width: ultima ? w - b : w, height: H - 2 * b)
            s.s2.frame = CGRect(x: ultima ? b : 0, y: b, width: ultima ? w - b : w, height: H - 2 * b)
            if ultima { s.s1.cornerRadius = regole.raggio; s.s2.cornerRadius = regole.raggio }
        }
        ombra.frame = CGRect(x: 0, y: b, width: W - b, height: H - 2 * b)
        sfumo.frame = ombra.bounds
        sfumo.cornerRadius = regole.raggio
        sfumo.maskedCorners = [.layerMaxXMinYCorner, .layerMaxXMaxYCorner]
    }

    // MARK: Fotografie delle pagine

    private func scatta(_ v: AnyView) -> CGImage? {
        let r = ImageRenderer(content: v.frame(width: misura.width, height: misura.height).environment(\.colorScheme, .light))
        r.scale = max(2, view.traitCollection.displayScale)
        r.isOpaque = false
        r.proposedSize = ProposedViewSize(misura)
        return r.cgImage
    }

    private func immagine(_ k: String) -> CGImage? {
        if let i = foto[k] { return i }
        let i = scatta(regole.pagina(k, misura, false))
        foto[k] = i
        return i
    }

    private func retro(_ rigido: Bool) -> CGImage? {
        if rigido {
            if retroRigidoFoto == nil { retroRigidoFoto = scatta((regole.retroRigido ?? regole.retro)(misura)) }
            return retroRigidoFoto
        }
        if retroFoto == nil { retroFoto = scatta(regole.retro(misura)) }
        return retroFoto
    }

    /// A pagina ferma prepara le vicine, una per volta, senza mai pesare su un gesto.
    private func prepara() {
        guard attivo, misura.width > 0 else { return }
        let c = regole.corrente(), a = regole.passo(c, 1), b = regole.passo(c, -1)
        var utili = [c]
        for k in [a, b, a.flatMap { regole.passo($0, 1) }, b.flatMap { regole.passo($0, -1) }] { if let k { utili.append(k) } }
        foto = foto.filter { utili.contains($0.key) }
        coda = utili.filter { foto[$0] == nil }
        attesa += 1
        let giro = attesa
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.pompa(giro) }
    }

    private func pompa(_ n: Int) {
        guard n == attesa, giro == nil, attivo else { return }
        if retroFoto == nil { _ = retro(false) } else if !coda.isEmpty { _ = immagine(coda.removeFirst()) } else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.012) { [weak self] in self?.pompa(n) }
    }

    private func svuota() {
        if giro != nil { ferma() }
        attesa += 1
        coda = []
        foto = [:]
        retroFoto = nil
        retroRigidoFoto = nil
        senzaAnimazione {
            sotto.layer.contents = nil
            for s in pezzi { s.fronte.contents = nil; s.dietro.contents = nil }
        }
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        guard giro == nil else { return }
        let c = regole.corrente()
        foto = foto.filter { $0.key == c }
    }

    // MARK: Pagina viva

    private func mostraViva() {
        guard misura.width > 0 else { return }
        let k = regole.corrente()
        vivaChiave = k
        viva.rootView = AnyView(regole.pagina(k, misura, true).environment(\.colorScheme, .light))
        viva.view.isHidden = false
    }

    /// Il contenuto è cambiato: si ridisegna la pagina e si rifanno le fotografie.
    func aggiorna(_ v: Int) {
        guard isViewLoaded else { versione = v; return }
        if v != versione {
            versione = v
            foto = [:]
            if giro == nil { mostraViva(); prepara() }
        } else if giro == nil, regole.corrente() != vivaChiave {
            mostraViva()
            prepara()
        }
    }

    /// Una vista sopra la pagina viva (il foglio della penna): si nasconde mentre si sfoglia.
    func copri(_ v: UIView?) {
        guard isViewLoaded, sopra !== v else { return }
        sopra?.removeFromSuperview()
        sopra = v
        guard let v else { return }
        v.frame = view.bounds
        v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        v.isHidden = giro != nil
        view.insertSubview(v, aboveSubview: viva.view)
    }

    /// La fotografia di una pagina non vale più (per esempio dopo un tratto di penna).
    func scaduta(_ k: String) {
        foto[k] = nil
        attesa += 1
        let n = attesa
        coda = [k]
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.pompa(n) }
    }

    /// Mentre si scrive a mano non si fotografa nulla: toglierebbe fluidità al tratto.
    func aspetta() { attesa += 1 }

    func rinfresca() {
        foto = [:]
        retroFoto = nil
        retroRigidoFoto = nil
        guard isViewLoaded, giro == nil else { return }
        mostraViva()
        prepara()
    }

    // MARK: Movimento

    private func posa(_ p: CGFloat) {
        guard let g = giro else { return }
        let n = Self.strisce
        let ritardo = g.rigido ? 0 : max(-16, min(16, g.v * 5))
        let c = g.rigido ? 0 : sin(.pi * p) * (Self.curva + ritardo) * .pi / 180
        let passo = c / CGFloat(n - 1)
        var a = -.pi * p + c / 2, x: CGFloat = 0, z: CGFloat = 0
        senzaAnimazione {
            for i in 0..<n {
                if i > 0 {
                    let d = pezzi[i].x - pezzi[i - 1].x
                    x += d * cos(a)
                    z -= d * sin(a)
                    a -= passo
                }
                pezzi[i].nodo.transform = CATransform3DRotate(CATransform3DMakeTranslation(x, 0, z), a, 0, 1, 0)
                let k = Float(abs(sin(a)))
                pezzi[i].s1.opacity = k * 0.17
                pezzi[i].s2.opacity = k * 0.18
            }
            ombra.layer.opacity = Float((1 - p) * min(1, p * 9) * 0.5)
        }
    }

    private func comincia(_ verso: Int, _ k: String?, tenuto: Bool) -> Bool {
        if giro != nil { ferma() }
        guard misura.width > 0 else { return false }
        let c = regole.corrente()
        if k == nil, verso < 0 { return false }
        let sopra = verso > 0 ? c : (k ?? c)
        let rigido = regole.rigida(sopra)
        attesa += 1
        guard let im = immagine(sopra) else { return false }
        let base = verso > 0 ? k.flatMap { immagine($0) } : immagine(c)
        let re = retro(rigido)
        giro = Giro(verso: verso, a: k, p: verso > 0 ? 0 : 1, massimo: k == nil ? 0.11 : 1, rigido: rigido, tenuto: tenuto)
        senzaAnimazione {
            taglia(rigido: rigido)
            for s in pezzi { s.fronte.contents = im; s.dietro.contents = re }
            sotto.layer.contents = base
        }
        posa(giro!.p)
        senzaAnimazione {
            sotto.isHidden = false
            scena.isHidden = false
            viva.view.isHidden = true
            self.sopra?.isHidden = true
        }
        return true
    }

    private func ferma() {
        battito.ferma()
        guard let g = giro else { return }
        giro = nil
        let k = regole.corrente()
        if g.fatto {
            // sotto resta la fotografia della nuova pagina finché quella viva non è pronta
            senzaAnimazione {
                sotto.layer.contents = immagine(k)
                sotto.isHidden = false
                viva.view.isHidden = true
                scena.isHidden = true
                ombra.layer.opacity = 0
            }
            vivaChiave = k
            viva.rootView = AnyView(regole.pagina(k, misura, true).environment(\.colorScheme, .light))
            regole.atterrata(k)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.giro == nil else { return }
                self.viva.view.isHidden = false
                self.sopra?.isHidden = false
            }
        } else {
            senzaAnimazione {
                viva.view.isHidden = false
                sopra?.isHidden = false
                scena.isHidden = true
                ombra.layer.opacity = 0
            }
        }
        prepara()
    }

    private func assesta(_ si: Bool) {
        guard var g = giro else { return }
        let ok = si && g.a != nil
        g.meta = (g.verso > 0) == ok ? 1 : 0
        g.tenuto = false
        g.fatto = ok
        giro = g
        if ok, let k = g.a {
            Tocco.gira()
            regole.imposta(k)
            regole.girata(k, g.verso)
        }
        let K: CGFloat = g.rigido ? 85 : 150, C = 2 * K.squareRoot()
        battito.parti { [weak self] dt in
            guard let self, var g = self.giro, let m = g.meta else { return false }
            let h = CGFloat(dt) / 2
            for _ in 0..<2 {
                g.v += (-K * (g.p - m) - C * g.v) * h
                g.p += g.v * h
            }
            if (g.p <= 0 && m == 0) || (g.p >= 1 && m == 1) || (abs(g.p - m) < 0.003 && abs(g.v) < 0.05) {
                self.giro = g
                self.ferma()
                return false
            }
            g.p = max(0, min(1, g.p))
            self.giro = g
            self.posa(g.p)
            return true
        }
    }

    /// Gira fino a una pagina qualsiasi, anche lontana.
    func vai(_ k: String, verso: Int? = nil) {
        if giro != nil { ferma() }
        guard k != regole.corrente() else { return }
        let d = verso ?? regole.ordine(k, regole.corrente())
        if UIAccessibility.isReduceMotionEnabled || misura.width == 0 || view.window == nil {
            regole.imposta(k)
            regole.girata(k, d)
            mostraViva()
            prepara()
            regole.atterrata(k)
            return
        }
        guard comincia(d, k, tenuto: false) else { return }
        giro?.v = CGFloat(d) * 2.2
        assesta(true)
    }

    /// Un piccolo sollevamento: fa capire che si sfoglia.
    func accenno() {
        guard giro == nil, !UIAccessibility.isReduceMotionEnabled, view.window != nil else { return }
        guard comincia(1, regole.passo(regole.corrente(), 1), tenuto: false) else { return }
        giro?.v = 1.5
        assesta(false)
    }

    // MARK: Dito

    private func agganciato(_ d: Int) -> Bool {
        if let g = giro, !g.tenuto { ferma() }
        let k = regole.passo(regole.corrente(), d)
        if d < 0, k == nil { return false }
        view.window?.endEditing(true)
        return comincia(d, k, tenuto: true)
    }

    private func bordo(_ d: Int, _ dx: CGFloat) -> CGFloat {
        let x = acos(max(-1, 1 - 1.75 * max(0, CGFloat(-d) * dx) / misura.width)) / .pi
        return d > 0 ? x : 1 - x
    }

    private func trascina(_ dx: CGFloat) {
        guard let g = giro, g.tenuto else { return }
        let segno = dx < 0 ? 1 : -1
        if dx != 0, segno != g.verso {
            // il dito è tornato oltre il punto di partenza: si gira dall'altra parte
            let k = regole.passo(regole.corrente(), segno)
            if !(segno < 0 && k == nil) { _ = comincia(segno, k, tenuto: true) }
        }
        guard var t = giro else { return }
        var p = bordo(t.verso, dx)
        if t.massimo < 1 { p = t.massimo * (1 - exp(-p / t.massimo * 0.8)) }
        t.p = p
        giro = t
        posa(p)
    }

    private func lascia(_ vx: CGFloat, annullato: Bool) {
        guard let g = giro, g.tenuto else { return }
        let avanti = CGFloat(-g.verso) * vx / 1000, x = g.verso > 0 ? g.p : 1 - g.p
        giro?.v = g.a == nil ? 0 : CGFloat(g.verso) * max(-6, min(6, avanti * 1000 / misura.width * 0.9))
        assesta(!annullato && (avanti > 0.25 || (x > 0.36 && avanti > -0.2)))
    }

    #if DEBUG
    /// Solo per le prove: tiene il foglio fermo a metà giro.
    func posaFissa(_ p: CGFloat, verso: Int) {
        guard comincia(verso, regole.passo(regole.corrente(), verso), tenuto: true) else { return }
        giro?.p = p
        posa(p)
    }
    #endif
}
