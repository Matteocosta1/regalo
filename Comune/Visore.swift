import SwiftUI
import UIKit

/// Visore a tutto schermo: due dita per ingrandire, doppio tocco, si trascina giù per chiudere.
struct FotoAperta: Equatable {
    var immagine: UIImage
    var titolo: String
    /// Da dove si apre, in coordinate dello schermo
    var da: CGRect
}

struct Visore: UIViewRepresentable {
    let foto: FotoAperta
    let chiudi: () -> Void

    func makeUIView(context: Context) -> VisoreView {
        let v = VisoreView()
        v.chiudi = chiudi
        v.carica(foto)
        return v
    }

    func updateUIView(_ v: VisoreView, context: Context) { v.chiudi = chiudi }
}

final class VisoreView: UIView, UIScrollViewDelegate, UIGestureRecognizerDelegate {
    var chiudi: () -> Void = {}
    private let fondo = UIView(), rullo = UIScrollView(), quadro = UIImageView(), titolo = UILabel(), pillola = UIView()
    private let croce = UIButton(type: .system)
    private var foto: FotoAperta?
    private var aperto = false
    private var largo: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        fondo.backgroundColor = UIColor(hex: 0x0B0C10)
        fondo.alpha = 0
        addSubview(fondo)
        rullo.delegate = self
        rullo.minimumZoomScale = 1
        rullo.maximumZoomScale = 5
        rullo.showsVerticalScrollIndicator = false
        rullo.showsHorizontalScrollIndicator = false
        rullo.contentInsetAdjustmentBehavior = .never
        rullo.clipsToBounds = false
        addSubview(rullo)
        quadro.contentMode = .scaleAspectFill
        quadro.clipsToBounds = true
        rullo.addSubview(quadro)

        pillola.backgroundColor = UIColor(hex: 0x0B0C10, 0.55)
        pillola.layer.cornerRadius = 15
        pillola.isUserInteractionEnabled = false
        titolo.font = UIFont.systemFont(ofSize: 14.5, weight: .semibold)
        titolo.textColor = .white
        titolo.textAlignment = .center
        pillola.addSubview(titolo)
        addSubview(pillola)
        croce.setTitle("✕", for: .normal)
        croce.titleLabel?.font = .systemFont(ofSize: 19)
        croce.tintColor = .white
        croce.backgroundColor = UIColor(hex: 0x0B0C10, 0.5)
        croce.layer.cornerRadius = 20
        croce.layer.borderWidth = 1.6
        croce.layer.borderColor = UIColor.white.cgColor
        croce.accessibilityLabel = "Chiudi"
        croce.addAction(UIAction { [weak self] _ in self?.esci() }, for: .touchUpInside)
        addSubview(croce)
        [croce, pillola].forEach { $0.alpha = 0 }

        let doppio = UITapGestureRecognizer(target: self, action: #selector(doppioTocco(_:)))
        doppio.numberOfTapsRequired = 2
        rullo.addGestureRecognizer(doppio)
        let giu = UIPanGestureRecognizer(target: self, action: #selector(trascina(_:)))
        giu.delegate = self
        giu.maximumNumberOfTouches = 1
        addGestureRecognizer(giu)
    }

    required init?(coder: NSCoder) { fatalError("non usato") }

    func carica(_ f: FotoAperta) {
        foto = f
        // già decodificata: altrimenti l'apertura perde qualche fotogramma
        quadro.image = f.immagine.preparingForDisplay() ?? f.immagine
        titolo.text = f.titolo
        pillola.isHidden = f.titolo.isEmpty
    }

    private var arrivo: CGRect {
        guard let i = foto?.immagine, i.size.width > 0 else { return bounds }
        let k = min(bounds.width / i.size.width, bounds.height / i.size.height)
        let m = CGSize(width: i.size.width * k, height: i.size.height * k)
        return CGRect(x: (bounds.width - m.width) / 2, y: (bounds.height - m.height) / 2, width: m.width, height: m.height)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        fondo.frame = bounds
        rullo.frame = bounds
        let su = max(16, safeAreaInsets.top + 6)
        croce.frame = CGRect(x: 16, y: su, width: 40, height: 40)
        let w = min(bounds.width - 140, titolo.intrinsicContentSize.width + 28)
        pillola.frame = CGRect(x: (bounds.width - w) / 2, y: su + 5, width: w, height: 30)
        titolo.frame = pillola.bounds.insetBy(dx: 12, dy: 0)
        guard bounds.width > 0, bounds.width != largo else { return }
        largo = bounds.width
        rullo.contentSize = bounds.size
        if aperto { quadro.frame = arrivo } else { entra() }
    }

    private func entra() {
        aperto = true
        guard let f = foto else { return }
        let parte = convert(f.da, from: nil)
        quadro.frame = f.da.isEmpty ? arrivo.insetBy(dx: 40, dy: 40) : parte
        quadro.layer.cornerRadius = 8
        let a = UIViewPropertyAnimator(duration: 0.42, dampingRatio: 0.88) {
            self.quadro.frame = self.arrivo
            self.quadro.layer.cornerRadius = 0
            self.fondo.alpha = 1
            [self.croce, self.pillola].forEach { $0.alpha = 1 }
        }
        a.startAnimation()
    }

    private func esci(_ v: CGFloat = 0) {
        isUserInteractionEnabled = false
        let dest = foto.map { convert($0.da, from: nil) } ?? .zero
        let vera = quadro.convert(quadro.bounds, to: self)
        rullo.setZoomScale(1, animated: false)
        rullo.transform = .identity
        rullo.contentOffset = .zero
        quadro.frame = convert(vera, to: rullo)
        let a = UIViewPropertyAnimator(duration: 0.32, dampingRatio: 0.92) {
            if dest.isEmpty { self.quadro.alpha = 0 } else { self.quadro.frame = dest; self.quadro.layer.cornerRadius = 8 }
            self.fondo.alpha = 0
            [self.croce, self.pillola].forEach { $0.alpha = 0 }
        }
        a.addCompletion { _ in self.chiudi() }
        a.startAnimation()
    }

    func viewForZooming(in s: UIScrollView) -> UIView? { quadro }

    func scrollViewDidZoom(_ s: UIScrollView) {
        let w = max(0, (s.bounds.width - s.contentSize.width) / 2), h = max(0, (s.bounds.height - s.contentSize.height) / 2)
        quadro.center = CGPoint(x: s.contentSize.width / 2 + w, y: s.contentSize.height / 2 + h)
    }

    @objc private func doppioTocco(_ g: UITapGestureRecognizer) {
        if rullo.zoomScale > 1.05 { rullo.setZoomScale(1, animated: true); return }
        let p = g.location(in: quadro), k: CGFloat = 2.6
        let m = CGSize(width: bounds.width / k, height: bounds.height / k)
        rullo.zoom(to: CGRect(x: p.x - m.width / 2, y: p.y - m.height / 2, width: m.width, height: m.height), animated: true)
    }

    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard let p = g as? UIPanGestureRecognizer else { return true }
        let v = p.velocity(in: self)
        return rullo.zoomScale <= 1.01 && abs(v.y) > abs(v.x)
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith altro: UIGestureRecognizer) -> Bool { altro.view === rullo && altro is UIPanGestureRecognizer }

    @objc private func trascina(_ g: UIPanGestureRecognizer) {
        let d = g.translation(in: self)
        switch g.state {
        case .changed:
            let k = max(0.72, 1 - abs(d.y) / bounds.height * 0.5)
            rullo.transform = CGAffineTransform(translationX: d.x, y: d.y).scaledBy(x: k, y: k)
            fondo.alpha = max(0.15, 1 - abs(d.y) / (bounds.height * 0.6))
        case .ended, .cancelled:
            if g.state == .ended, abs(d.y) > 110 || abs(g.velocity(in: self).y) > 900 { esci(); return }
            UIViewPropertyAnimator(duration: 0.3, dampingRatio: 0.85) {
                self.rullo.transform = .identity
                self.fondo.alpha = 1
            }.startAnimation()
        default: break
        }
    }
}
