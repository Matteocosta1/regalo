import LocalAuthentication
import SwiftUI
import UIKit

/// La serratura: Face ID parte da solo; il codice compare solo se il volto non viene riconosciuto.
@MainActor
@Observable
final class Serratura {
    enum Stato { case chiusa, guarda, fallita, libera }
    private(set) var stato: Stato = .chiusa
    @ObservationIgnored private var contesto: LAContext?
    /// Quante volte di fila si è riprovato da soli dopo un'interruzione del telefono.
    @ObservationIgnored private var riprese = 0

    static let chiaveCodice = "codice"
    static var codice: String? { Portachiavi.leggi(chiaveCodice) }
    /// Sui telefoni col tasto c'è l'impronta, non il volto: cambia il nome e il disegno, il resto è uguale.
    static let impronta: Bool = {
        let c = LAContext()
        _ = c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        return c.biometryType == .touchID
    }()
    static var nomeAccesso: String { impronta ? "Touch ID" : "Face ID" }

    func richiudi() {
        contesto?.invalidate()
        contesto = nil
        riprese = 0
        stato = .chiusa
    }

    func apri() {
        contesto = nil
        stato = .libera
    }

    func mostraCodice() { if stato != .libera { stato = .fallita } }

    func volto() {
        guard stato != .libera, stato != .guarda else { return }
        let c = LAContext()
        c.localizedFallbackTitle = ""
        var e: NSError?
        guard c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &e) else {
            stato = .fallita
            return
        }
        stato = .guarda
        contesto = c
        Task {
            var ok = false, errore: LAError.Code?
            do { ok = try await c.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "Aprire l'agenda") } catch { errore = (error as? LAError)?.code }
            #if DEBUG
            Prova.nota("volto: \(ok) errore \(errore?.rawValue ?? 0)")
            #endif
            guard contesto === c else { return }
            contesto = nil
            if ok {
                riprese = 0
                stato = .libera
            } else if let errore, [.systemCancel, .appCancel, .notInteractive, .invalidContext].contains(errore), riprese < 3 {
                // interrotto dal telefono (una chiamata, un avviso, l'app in secondo piano), non un volto sbagliato: si riprova
                riprese += 1
                stato = .chiusa
                try? await Task.sleep(for: .milliseconds(600))
                if stato == .chiusa, contesto == nil, UIApplication.shared.applicationState == .active { volto() }
            } else {
                riprese = 0
                stato = .fallita
                Tocco.errore()
            }
        }
    }

    /// Senza un codice proprio vale quello dell'iPhone.
    func codiceTelefono() {
        let c = LAContext()
        var e: NSError?
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else {
            // il telefono non ha nessun blocco: non c'è niente da proteggere
            apri()
            return
        }
        contesto = c
        Task {
            if (try? await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Aprire l'agenda")) == true { apri() }
        }
    }
}

/// La copertina in pelle: si apre col dito, girando sul dorso.
struct CopertinaPelle: UIViewRepresentable {
    let pelle: Pelle.Copertina?
    let libera: Bool
    let girata: () -> Void
    let aperta: () -> Void

    func makeUIView(context: Context) -> CopertinaUI {
        let v = CopertinaUI()
        updateUIView(v, context: context)
        return v
    }

    func updateUIView(_ v: CopertinaUI, context: Context) {
        v.girata = girata
        v.aperta = aperta
        v.vesti(pelle)
        v.libera = libera
    }
}

final class CopertinaUI: UIView {
    var girata: () -> Void = {}
    var aperta: () -> Void = {}
    var libera = false { didSet { if libera != oldValue { slaccia(libera) } } }

    private let piatto = CALayer(), cinghia = CALayer(), ombra = CAGradientLayer()
    private let battito = Battito()
    private let gesto = GestoSfoglio()
    private var p: CGFloat = 0, v: CGFloat = 0
    private var vestita: UIImage?
    private var tenuta = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        ombra.colors = [UIColor(hex: 0x14100A, 0.34).cgColor, UIColor(hex: 0x14100A, 0.1).cgColor, UIColor(hex: 0x14100A, 0).cgColor]
        ombra.locations = [0, 0.45, 1]
        ombra.startPoint = CGPoint(x: 0, y: 0.5)
        ombra.endPoint = CGPoint(x: 1, y: 0.5)
        ombra.anchorPoint = .zero
        ombra.opacity = 0
        layer.addSublayer(ombra)
        piatto.backgroundColor = UIColor(hex: 0x0B0B0D).cgColor
        piatto.anchorPoint = CGPoint(x: 0, y: 0.5)
        piatto.isDoubleSided = false
        layer.addSublayer(piatto)
        cinghia.anchorPoint = CGPoint(x: 1, y: 0.5)
        cinghia.isDoubleSided = false
        cinghia.shadowColor = UIColor.black.cgColor
        cinghia.shadowOpacity = 0.9
        cinghia.shadowRadius = 6
        cinghia.shadowOffset = CGSize(width: 0, height: 6)
        cinghia.isHidden = true
        piatto.addSublayer(cinghia)

        gesto.inizia = { [weak self] d in
            guard let self, self.libera, d == 1 else { return false }
            self.battito.ferma()
            self.v = 0
            self.tenuta = true
            return true
        }
        gesto.muove = { [weak self] dx in
            guard let self else { return }
            self.p = acos(max(-1, 1 - 1.75 * max(0, -dx) / self.bounds.width)) / .pi
            self.posa()
        }
        gesto.finisce = { [weak self] vx, no in
            guard let self else { return }
            self.tenuta = false
            let f = -vx / 1000
            self.v = max(-5, min(5, f * 1000 / self.bounds.width * 0.8))
            if !no, f > 0.25 || (self.p > 0.34 && f > -0.2) { self.apri() } else { self.va(0) }
        }
        addGestureRecognizer(gesto)
        isAccessibilityElement = true
        accessibilityLabel = "Copertina dell'agenda in pelle, Messina Autotrasporti"
    }

    required init?(coder: NSCoder) { fatalError("non usato") }

    override func accessibilityActivate() -> Bool {
        guard libera else { return false }
        apri()
        return true
    }

    func vesti(_ c: Pelle.Copertina?) {
        guard let c, vestita !== c.pelle else { return }
        let prima = vestita == nil
        vestita = c.pelle
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.35)
        CATransaction.setDisableActions(prima)
        piatto.contents = c.pelle.cgImage
        cinghia.contents = c.cinghia.cgImage
        cinghia.isHidden = false
        CATransaction.commit()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let m = bounds.size
        piatto.bounds = CGRect(origin: .zero, size: m)
        piatto.position = CGPoint(x: 0, y: m.height / 2)
        let w = (m.width * 0.43).rounded()
        cinghia.bounds = CGRect(x: 0, y: 0, width: w, height: 64)
        cinghia.position = CGPoint(x: m.width, y: m.height * 0.53 + 32)
        let forma = UIBezierPath(roundedRect: cinghia.bounds, byRoundingCorners: [.topLeft, .bottomLeft], cornerRadii: CGSize(width: 32, height: 32)).cgPath
        cinghia.shadowPath = forma
        ombra.bounds = CGRect(x: 0, y: 0, width: 80, height: m.height)
        posa()
        CATransaction.commit()
    }

    private func posa() {
        let w = bounds.width, H = bounds.height
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        var t = CATransform3DIdentity
        t.m34 = -1 / 1900
        piatto.transform = CATransform3DRotate(t, -.pi * p, 0, 1, 0)
        let a = CGFloat.pi * p, x = p < 0.5 ? w * cos(a) * 1900 / (1900 - w * sin(a)) : 0
        ombra.position = CGPoint(x: x, y: 0)
        ombra.bounds.size.height = H
        ombra.opacity = p < 0.5 ? Float(min(1, sin(a) * 2.2)) : 0
        CATransaction.commit()
    }

    /// La cinghia si slaccia appena la serratura è aperta.
    private func slaccia(_ si: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        var t = CATransform3DIdentity
        t.m34 = -1 / 700
        let fine = CATransform3DRotate(t, 112 * .pi / 180, 0, 1, 0)
        cinghia.transform = si ? fine : CATransform3DIdentity
        cinghia.opacity = si ? 0 : 1
        CATransaction.commit()
        guard si, window != nil else { return }
        let g = CABasicAnimation(keyPath: "transform")
        g.fromValue = CATransform3DIdentity
        g.toValue = fine
        g.duration = 0.55
        g.timingFunction = CAMediaTimingFunction(controlPoints: 0.55, 0, 0.3, 1)
        let o = CAKeyframeAnimation(keyPath: "opacity")
        o.values = [1, 1, 0]
        o.keyTimes = [0, 0.74, 1]
        o.duration = 0.57
        for x in [g, o] as [CAAnimation] { x.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120) }
        cinghia.add(g, forKey: "gira")
        cinghia.add(o, forKey: "sfuma")
        // un piccolo sollevamento: fa capire che si sfoglia
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self, self.libera, self.p == 0, !self.tenuta, !UIAccessibility.isReduceMotionEnabled else { return }
            self.va(0.045) { [weak self] in self?.va(0) }
        }
    }

    private func apri() {
        Tocco.gira()
        girata()
        va(1) { [weak self] in self?.aperta() }
    }

    private func va(_ meta: CGFloat, poi: (() -> Void)? = nil) {
        let K: CGFloat = 95, C = 2 * K.squareRoot()
        battito.parti { [weak self] dt in
            guard let self else { return false }
            let h = CGFloat(dt) / 2
            for _ in 0..<2 {
                self.v += (-K * (self.p - meta) - C * self.v) * h
                self.p += self.v * h
            }
            if (abs(self.p - meta) < 0.002 && abs(self.v) < 0.04) || (self.p < 0 && meta == 0) || (self.p > 1 && meta == 1) {
                self.p = meta
                self.v = 0
                self.posa()
                self.battito.ferma()
                poi?()
                return false
            }
            self.posa()
            return true
        }
    }

    #if DEBUG
    func posaFissa(_ q: CGFloat) { p = q; posa() }
    #endif
}

/// Copertina, Face ID e codice.
struct VistaCopertina: View {
    let modello: Modello
    let serratura: Serratura
    @State private var pelle: Pelle.Copertina?
    @State private var respira = false
    @State private var no = false

    var body: some View {
        GeometryReader { g in
            let m = CGSize(width: g.size.width, height: g.size.height)
            ZStack(alignment: .bottom) {
                CopertinaPelle(pelle: pelle ?? Pelle.attesa(m), libera: serratura.stato == .libera) {
                    if modello.dati.scelte.saluto { Voce.comune.di(Giorno.saluto + ", " + modello.dati.scelte.nome + ".") }
                } aperta: {
                    modello.aperta = true
                }
                VStack(spacing: 12) {
                    if modello.dati.scelte.volto {
                        Button { serratura.volto() } label: {
                            Group {
                                if Serratura.impronta { Image(systemName: "touchid").font(.system(size: 33, weight: .light)) } else {
                                    Icona("M4 8V6a2 2 0 0 1 2-2h2M16 4h2a2 2 0 0 1 2 2v2M20 16v2a2 2 0 0 1-2 2h-2M8 20H6a2 2 0 0 1-2-2v-2M9 9v2M15 9v2M12 9v4h-1M9 15.5c1.8 1.4 4.2 1.4 6 0", 36, 1.4)
                                }
                            }
                                .scaleEffect(respira ? 1.18 : 1)
                                .opacity(respira ? 0.55 : 1)
                                .frame(width: 56, height: 56)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .offset(x: no ? -9 : 0)
                        .opacity(0.85)
                        .accessibilityLabel(Serratura.nomeAccesso)
                    }
                    if serratura.stato == .fallita || !modello.dati.scelte.volto {
                        Button {
                            if Serratura.codice != nil { modello.scheda = .codice } else { serratura.codiceTelefono() }
                        } label: {
                            HStack(spacing: 7) {
                                Icona(Segno.rett(5, 11, 14, 9, 2) + "M8 11V8a4 4 0 0 1 8 0v3", 17, 1.7)
                                Text("Codice").font(.custom("Barlow-SemiBold", fixedSize: 13))
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 38)
                            .background(Color(hex: 0x08080A, 0.45), in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(lineWidth: 1.3))
                        }
                        .buttonStyle(Premi())
                        .transition(.opacity)
                    }
                }
                .foregroundStyle(Color(hex: 0xE8E6E1))
                .padding(.bottom, 54)
                .opacity(serratura.stato == .libera ? 0 : 1)
                .animation(.easeOut(duration: 0.3), value: serratura.stato)
                .allowsHitTesting(serratura.stato != .libera)
            }
            .task(id: Int(m.width)) {
                guard m.width > 50 else { return }
                let s = UITraitCollection.current.displayScale
                pelle = await Task.detached(priority: .userInitiated) { await Pelle.copertina(m, scala: max(2, s)) }.value
            }
        }
        .ignoresSafeArea()
        .onChange(of: serratura.stato, initial: true) { _, s in
            withAnimation(s == .guarda ? .easeInOut(duration: 0.45).repeatForever(autoreverses: true) : .easeOut(duration: 0.2)) { respira = s == .guarda }
            if s == .fallita {
                no = true
                withAnimation(.spring(duration: 0.35, bounce: 0.75)) { no = false }
            }
        }
    }
}

/// Il tastierino del codice.
struct Tastierino: View {
    enum Uso { case apri, nuovo }
    let uso: Uso
    let fatto: (String) -> Void
    @State private var cifre = ""
    @State private var prima = ""
    @State private var no = false
    @Environment(\.tema) private var tema

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TitoloScheda(uso == .apri ? "Codice" : prima.isEmpty ? "Nuovo" : "Conferma")
            HStack(spacing: 16) {
                ForEach(0..<4, id: \.self) { i in
                    Circle().strokeBorder(tema.tinta, lineWidth: 1.6)
                        .background(Circle().fill(i < cifre.count ? tema.tinta : .clear))
                        .frame(width: 15, height: 15)
                }
            }
            .offset(x: no ? -9 : 0)
            .frame(maxWidth: .infinity)
            .padding(.bottom, 18)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "⌫"], id: \.self) { k in
                    if k.isEmpty { Color.clear.frame(height: 54) } else {
                        Button { premi(k) } label: {
                            Text(k).font(.custom("BarlowCondensed-SemiBold", fixedSize: 25)).foregroundStyle(tema.inchiostro)
                                .frame(maxWidth: .infinity, minHeight: 54)
                                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(tema.rigo, lineWidth: 1.4))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(Premi(scala: 0.94))
                    }
                }
            }
            .frame(maxWidth: 270)
            .frame(maxWidth: .infinity)
        }
    }

    private func premi(_ k: String) {
        Tocco.lieve()
        if k == "⌫" { cifre = String(cifre.dropLast()); return }
        guard cifre.count < 4 else { return }
        cifre += k
        guard cifre.count == 4 else { return }
        let c = cifre
        Task {
            try? await Task.sleep(for: .milliseconds(180))
            switch uso {
            case .apri: c == Serratura.codice ? fatto(c) : sbaglia()
            case .nuovo:
                if prima.isEmpty { prima = c; cifre = "" } else if prima == c { fatto(c) } else { sbaglia(); prima = "" }
            }
        }
    }

    private func sbaglia() {
        Tocco.errore()
        no = true
        withAnimation(.spring(duration: 0.38, bounce: 0.75)) { no = false }
        cifre = ""
    }
}
