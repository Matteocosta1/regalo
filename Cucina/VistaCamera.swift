import SwiftUI

/// La fotocamera della cucina: il frigo da riconoscere, o il codice a barre da leggere.
struct VistaObiettivo: View {
    let modello: Cambusa
    let uso: Cambusa.Camera

    @State private var obiettivo = Obiettivo()
    @State private var foto: UIImage?
    @State private var trovati: [Etichetta] = []
    @State private var visti = 0
    @State private var lavora = false
    @State private var fatto = false
    @State private var giu = false
    @State private var lampo = 0.0
    @State private var messaggio = ""
    @State private var letto = ""
    @State private var turno = 0
    @Environment(\.openURL) private var apriURL

    var body: some View {
        GeometryReader { g in
            let w = min(g.size.width - 40, (g.size.height - 190) * 0.75, 460), m = CGSize(width: max(120, w), height: max(160, w / 0.75))
            VStack(spacing: 18) {
                Spacer(minLength: 0)
                quadro(m)
                    .frame(width: m.width, height: m.height)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                piede.frame(minHeight: 70)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
            .overlay(alignment: .top) {
                HStack {
                    Button { esci() } label: { Text("✕").font(.system(size: 18)).frame(width: 40, height: 40).overlay(Circle().strokeBorder(.white, lineWidth: 1.6)).contentShape(Circle()) }.accessibilityLabel("Chiudi")
                    Spacer()
                    Text(uso == .frigo ? "FRIGO" : "SCANNER").font(Lettera.forte(12)).tracking(1.9)
                }
                .padding(.horizontal, 16).padding(.top, 10)
            }
        }
        .foregroundStyle(.white)
        .background(Color(hex: 0x10131C).ignoresSafeArea())
        .environment(\.tema, .cucina)
        .task { await obiettivo.accendi { c in Task { await codice(c) } } }
        .onDisappear {
            turno += 1
            obiettivo.spegni()
        }
    }

    @ViewBuilder
    private func quadro(_ m: CGSize) -> some View {
        ZStack {
            Color(hex: 0x2A2F3B)
            if let f = foto {
                Image(uiImage: f).resizable().scaledToFill().frame(width: m.width, height: m.height)
            } else if obiettivo.stato == .pronto { Anteprima(obiettivo: obiettivo).transition(.opacity) } else if obiettivo.stato == .negato {
                VStack(spacing: 14) {
                    Text("La fotocamera è spenta per questa app.").font(Lettera.medio(16)).multilineTextAlignment(.center)
                    Button("Impostazioni") { if let u = URL(string: UIApplication.openSettingsURLString) { apriURL(u) } }.buttonStyle(Tasto(colore: .white))
                }
                .padding(24)
            }
            if uso == .codice {
                RoundedRectangle(cornerRadius: 14).strokeBorder(.white, lineWidth: 2).frame(width: m.width * 0.8, height: m.height * 0.42)
            }
            ForEach(Array(trovati.prefix(visti).enumerated()), id: \.offset) { _, e in etichetta(e, m) }
            if lavora || (uso == .codice && obiettivo.stato == .pronto) { linea(m) }
            Color.white.opacity(lampo).allowsHitTesting(false)
        }
    }

    private func etichetta(_ e: Etichetta, _ m: CGSize) -> some View {
        let x: CGFloat = m.width * CGFloat(e.x) / 100, y: CGFloat = m.height * CGFloat(e.y) / 100
        let dove = CGPoint(x: max(44, min(m.width - 44, x)), y: max(16, min(m.height - 16, y)))
        return Text(e.nome).font(Lettera.forte(11)).foregroundStyle(Color.cobalto).padding(.horizontal, 8).frame(height: 21)
            .background(Color.ceramica.opacity(0.94), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.cobalto, lineWidth: 1.2))
            .fixedSize()
            .position(dove)
            .transition(.scale(scale: 0.6).combined(with: .opacity))
    }

    /// La riga di luce che scorre mentre si legge.
    private func linea(_ m: CGSize) -> some View {
        let y: CGFloat = giu ? m.height - 2 : 2
        return Rectangle().fill(Color.limone).frame(height: 3)
            .shadow(color: .limone, radius: 8)
            .position(x: m.width / 2, y: y)
            .onAppear { withAnimation(.linear(duration: 1.25).repeatForever(autoreverses: true)) { giu = true } }
            .onDisappear { giu = false }
    }

    @ViewBuilder
    private var piede: some View {
        if !messaggio.isEmpty {
            VStack(spacing: 12) {
                Text(messaggio).font(Lettera.medio(15)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Button("Riprova") { riprova() }.buttonStyle(Tasto(colore: .white))
            }
            .padding(.horizontal, 24)
        } else if uso == .codice {
            Text(lavora ? "Cerco il prodotto" : "Inquadri il codice").font(Lettera.forte(14))
        } else if foto == nil {
            Button { Task { await scatta() } } label: {
                Circle().strokeBorder(.white, lineWidth: 3).frame(width: 70, height: 70).overlay(Circle().strokeBorder(.white, lineWidth: 1.6).frame(width: 54, height: 54))
            }
            .buttonStyle(Premi(scala: 0.9)).accessibilityLabel("Scatta").disabled(obiettivo.stato != .pronto)
        } else {
            HStack(spacing: 14) {
                Text(visti == 0 && lavora ? "Guardo nel frigo" : visti == 1 ? "1 prodotto" : "\(visti) prodotti").font(Lettera.forte(14)).monospacedDigit().contentTransition(.numericText())
                if fatto { Button("Ricette") { usa() }.buttonStyle(Tasto(colore: .white)).transition(.opacity) }
            }
        }
    }

    private func esci() { withAnimation(.easeOut(duration: 0.22)) { modello.camera = nil } }

    private func riprova() {
        messaggio = ""
        foto = nil
        trovati = []
        visti = 0
        fatto = false
        letto = ""
        lavora = false
        Task { await obiettivo.accendi { c in Task { await codice(c) } } }
    }

    // MARK: Frigo

    private func scatta() async {
        guard foto == nil, !lavora else { return }
        turno += 1
        let mio = turno
        Tocco.lieve()
        lampo = 0.95
        withAnimation(.easeOut(duration: 0.45)) { lampo = 0 }
        guard let p = await obiettivo.scatta(), mio == turno else { return }
        let i = await p.ritaglio(0.75)
        guard mio == turno else { return }
        foto = i
        lavora = true
        obiettivo.spegni()
        do {
            let r = try await Servizio.frigo(i)
            guard mio == turno else { return }
            var gia: Set<String> = []
            trovati = r.compactMap { x in
                let n = x.nome.pulita.maiuscola
                guard !n.isEmpty, gia.insert(n.piana).inserted else { return nil }
                return Etichetta(nome: n, x: x.x, y: x.y)
            }
            if trovati.isEmpty { lavora = false; messaggio = "Non riconosco prodotti in questa foto."; return }
            for n in 1...trovati.count {
                withAnimation(.spring(duration: 0.3, bounce: 0.3)) { visti = n }
                Tocco.lieve()
                try? await Task.sleep(for: .milliseconds(trovati.count > 16 ? 90 : 150))
                guard mio == turno else { return }
            }
            withAnimation { lavora = false; fatto = true }
        } catch {
            guard mio == turno else { return }
            lavora = false
            messaggio = Servizio.spiega(error)
        }
    }

    private func usa() {
        let m = modello
        if let v = m.dati.fotoFrigo { Fototeca.butta(v) }
        m.dati.fotoFrigo = nil
        m.dati.etichette = trovati
        m.dati.frigo = trovati.map(\.nome)
        m.entrata += 1
        esci()
        // la foto si salva mentre la pagina entra, senza rallentarla
        if let f = foto { Task { m.dati.fotoFrigo = await Fototeca.metti(f, lato: 1800) } }
    }

    // MARK: Codice a barre

    private func codice(_ c: String) async {
        guard uso == .codice, !lavora, messaggio.isEmpty, c != letto else { return }
        letto = c
        lavora = true
        turno += 1
        let mio = turno
        Tocco.gira()
        let r = await Scanner.cerca(c)
        guard mio == turno else { return }
        lavora = false
        switch r {
        case .trovato(let p):
            let m = modello
            m.dati.prodotti.removeAll { $0.codice == p.codice }
            m.dati.prodotti.insert(p, at: 0)
            if m.dati.prodotti.count > 60 { m.dati.prodotti.removeLast() }
            esci()
            try? await Task.sleep(for: .milliseconds(240))
            m.scheda = .prodotto(p)
        case .sconosciuto: messaggio = "Questo prodotto non è in archivio."
        case .rete: messaggio = "Manca la connessione. Riprovi fra poco."
        }
    }
}

enum Frigo {
    /// La foto del frigo con sopra i nomi dei prodotti, per guardarla ingrandita.
    @MainActor
    static func conEtichette(_ i: UIImage, _ e: [Etichetta]) -> UIImage {
        guard !e.isEmpty else { return i }
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        let m = CGSize(width: i.size.width * i.scale, height: i.size.height * i.scale), s = m.width * 0.028
        let font = UIFont(name: "Figtree-SemiBold", size: s) ?? .boldSystemFont(ofSize: s)
        return UIGraphicsImageRenderer(size: m, format: f).image { _ in
            i.draw(in: CGRect(origin: .zero, size: m))
            for x in e {
                let t = x.nome as NSString, a: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor(Color.cobalto)]
                let b = t.size(withAttributes: a), w = b.width + s * 1.5, h = s * 1.95
                let cx: CGFloat = m.width * CGFloat(x.x) / 100, cy: CGFloat = m.height * CGFloat(x.y) / 100
                let sx: CGFloat = max(4, min(m.width - w - 4, cx - w / 2)), sy: CGFloat = max(4, min(m.height - h - 4, cy - h / 2))
                let r = CGRect(x: sx, y: sy, width: w, height: h)
                let p = UIBezierPath(roundedRect: r, cornerRadius: h / 2)
                UIColor(Color.ceramica).withAlphaComponent(0.94).setFill()
                p.fill()
                UIColor(Color.cobalto).setStroke()
                p.lineWidth = s * 0.11
                p.stroke()
                t.draw(at: CGPoint(x: r.midX - b.width / 2, y: r.midY - b.height / 2), withAttributes: a)
            }
        }
    }
}
