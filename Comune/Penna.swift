import CryptoKit
import Observation
import PencilKit
import SwiftUI

/// L'inchiostro: dito o Apple Pencil, con la penna di Apple.
/// Il dito scrive solo a penna aperta; con la Pencil (iPad) si scrive subito e il dito continua a sfogliare.
@MainActor
@Observable
final class Penna: NSObject, PKCanvasViewDelegate {
    enum Strumento: Int { case penna, evidenzia, gomma, tastiera }
    /// I primi tre sono di tutti e due; il giallo è solo dell'evidenziatore.
    static let colori: [UIColor] = [UIColor(hex: 0x1B3A9C), UIColor(hex: 0x17181C), UIColor(hex: 0xCF2A20), UIColor(hex: 0xF3C21B)]
    static let nomi = ["Blu", "Nero", "Rosso", "Giallo"]

    private(set) var attiva = false
    private(set) var strumento: Strumento = .penna
    /// Penna ed evidenziatore ricordano ognuno il proprio colore.
    private(set) var tinte: [Strumento: Int] = [.penna: 0, .evidenzia: 3]
    /// L'ultimo che scriveva: è lui che cambia colore, anche se intanto si è presa la gomma.
    private(set) var ultimo: Strumento = .penna
    var colore: Int { tinte[ultimo] ?? 0 }
    var tavolozza: [Int] { ultimo == .evidenzia ? [0, 1, 2, 3] : [0, 1, 2] }
    /// Una Pencil ha già scritto: da lì in poi il dito sfoglia sempre.
    private(set) var matita = false

    @ObservationIgnored let tela = PKCanvasView()
    /// La pagina che sta sulla tela: finché c'è, la pagina viva non disegna il suo inchiostro.
    private(set) var chiave: String?
    @ObservationIgnored var cambiato: (String, PKDrawing) -> Void = { _, _ in }
    /// Comincia un tratto: da qui alla fine il telefono deve pensare solo all'inchiostro
    @ObservationIgnored var comincia: () -> Void = {}
    /// Tocco del dito sulla pagina quando la tela è lì solo per la Pencil
    @ObservationIgnored var toccata: (CGPoint) -> Void = { _ in }
    @ObservationIgnored private var carico = false
    @ObservationIgnored private var vistaMatita = false
    @ObservationIgnored private lazy var tocco = UITapGestureRecognizer(target: self, action: #selector(tap(_:)))
    static let conPencil = UIDevice.current.userInterfaceIdiom == .pad

    override init() {
        super.init()
        tela.delegate = self
        tela.backgroundColor = .clear
        tela.isOpaque = false
        tela.overrideUserInterfaceStyle = .light
        tela.isScrollEnabled = false
        tela.showsVerticalScrollIndicator = false
        tela.showsHorizontalScrollIndicator = false
        tela.contentInsetAdjustmentBehavior = .never
        tocco.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
        tela.addGestureRecognizer(tocco)
        applica()
    }

    /// Mette sulla tela il disegno di una pagina.
    func mostra(_ k: String, _ d: PKDrawing) {
        guard chiave != k else { return }
        chiave = k
        carico = true
        tela.drawing = d
        carico = false
        tela.undoManager?.removeAllActions(withTarget: tela)
    }

    func dimentica() { if chiave != nil { chiave = nil } }

    func apri(_ s: Strumento? = nil) {
        if let s { strumento = s }
        attiva = true
        applica()
    }

    func chiudi() {
        guard attiva else { return }
        attiva = false
        applica()
    }

    func scegli(_ s: Strumento) {
        strumento = s
        applica()
        Tocco.lieve()
    }

    func scegli(colore c: Int) {
        if strumento != .penna, strumento != .evidenzia { strumento = ultimo }
        tinte[strumento] = c
        applica()
        Tocco.lieve()
    }

    func annulla() {
        Tocco.lieve()
        tela.undoManager?.undo()
    }

    /// true = il tocco serve alla penna, il libro non deve sfogliare
    func vuole(_ t: UITouch) -> Bool {
        if t.type == .pencil { vistaMatita = true; return chiave != nil }
        return attiva && strumento != .tastiera && !matita
    }

    private func applica() {
        if strumento == .penna || strumento == .evidenzia { ultimo = strumento }
        switch strumento {
        // la gomma toglie solo dove passa, non tutto il tratto
        case .gomma: tela.tool = PKEraserTool(.fixedWidthBitmap, width: 15)
        case .evidenzia: tela.tool = PKInkingTool(.marker, color: Self.colori[tinte[.evidenzia] ?? 3].withAlphaComponent(0.4), width: 17)
        default: tela.tool = PKInkingTool(.pen, color: Self.colori[tinte[.penna] ?? 0], width: 3.2)
        }
        tela.drawingPolicy = attiva && strumento != .tastiera && !matita ? .anyInput : .pencilOnly
        tocco.isEnabled = !attiva || strumento == .tastiera
        tela.isUserInteractionEnabled = strumento != .tastiera || !attiva
    }

    @objc private func tap(_ g: UITapGestureRecognizer) { toccata(g.location(in: tela)) }

    func canvasViewDidBeginUsingTool(_ c: PKCanvasView) { comincia() }

    /// Finito il primo tratto con la Pencil si apre la barra e il dito torna a sfogliare.
    func canvasViewDidEndUsingTool(_ c: PKCanvasView) {
        guard vistaMatita else { return }
        if !matita { matita = true; applica() }
        if !attiva { apri(strumento == .tastiera ? .penna : nil) }
    }

    func canvasViewDrawingDidChange(_ c: PKCanvasView) {
        guard !carico, let k = chiave else { return }
        cambiato(k, c.drawing)
    }
}

/// L'inchiostro come immagine, per la pagina ferma e per lo sfoglio.
@MainActor
enum Inchiostro {
    private static let memoria: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 6
        return c
    }()

    static func disegno(_ d: Data?, largo: Double, su w: CGFloat) -> PKDrawing {
        guard let d, let p = try? PKDrawing(data: d) else { return PKDrawing() }
        guard largo > 0, abs(largo - w) > 0.5 else { return p }
        let k = w / largo
        return p.transformed(using: CGAffineTransform(scaleX: k, y: k))
    }

    static func immagine(_ d: Data?, largo: Double, misura: CGSize, scala: CGFloat) -> UIImage? {
        guard let d, misura.width > 0 else { return nil }
        // Data.hashValue guarda solo i primi byte: per non confondere due disegni serve l'impronta intera
        let k = "\(Insecure.MD5.hash(data: d).map { String($0, radix: 16) }.joined())-\(Int(misura.width))x\(Int(misura.height))" as NSString
        if let i = memoria.object(forKey: k) { return i }
        let p = disegno(d, largo: largo, su: misura.width)
        guard !p.strokes.isEmpty else { return nil }
        var i = UIImage()
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            i = p.image(from: CGRect(origin: .zero, size: misura), scale: scala)
        }
        memoria.setObject(i, forKey: k)
        return i
    }
}

/// La barra degli strumenti: prende il posto delle sezioni mentre si scrive.
struct BarraPenna: View {
    let penna: Penna
    let tinta: Color
    let rosso: Color
    var voce: (() -> Void)?
    var detta = false
    let tastiera: () -> Void
    let elimina: () -> Void

    var body: some View {
        HStack(spacing: 1) {
            tasto(Dis.penna, "Penna", .penna)
            tasto(Dis.evidenzia, "Evidenziatore", .evidenzia)
            tasto(Dis.gomma, "Gomma", .gomma)
            ForEach(penna.tavolozza, id: \.self) { i in
                let c = Color(uiColor: Penna.colori[i])
                Button { penna.scegli(colore: i) } label: {
                    Circle().fill(c).frame(width: 17, height: 17)
                        .overlay(Circle().inset(by: -3.2).stroke(c, lineWidth: 1.6).opacity(penna.colore == i ? 1 : 0))
                        .frame(maxWidth: 31, minHeight: 44).frame(maxWidth: .infinity)
                }
                .accessibilityLabel(Penna.nomi[i])
                .accessibilityAddTraits(penna.colore == i ? .isSelected : [])
            }
            tasto(Dis.tastiera, "Tastiera", .tastiera)
            if let voce { semplice(Dis.microfono, "Voce", detta ? rosso : nil, voce) }
            semplice(Dis.annulla, "Annulla", nil) { penna.annulla() }
            semplice(Dis.cestino, "Elimina", rosso, elimina)
        }
        .buttonStyle(Premi(scala: 0.88))
        .foregroundStyle(Color(hex: 0x5A6278))
        .padding(.horizontal, 6)
    }

    private func tasto(_ d: String, _ nome: String, _ s: Penna.Strumento) -> some View {
        let su = penna.strumento == s
        return Button {
            penna.scegli(s)
            if s == .tastiera { tastiera() }
        } label: {
            Icona(d, 22, 1.6).foregroundStyle(su ? tinta : Color(hex: 0x5A6278))
                .frame(maxWidth: 37, minHeight: 40)
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(su ? tinta : .clear, lineWidth: 1.5))
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .accessibilityLabel(nome)
        .accessibilityAddTraits(su ? .isSelected : [])
    }

    private func semplice(_ d: String, _ nome: String, _ c: Color?, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            Icona(d, 22, 1.6).foregroundStyle(c ?? Color(hex: 0x5A6278)).frame(maxWidth: .infinity, minHeight: 44)
        }
        .accessibilityLabel(nome)
    }
}
