import XCTest

// Prove con il dito nel simulatore: si tocca l'app come farebbe una persona e si guarda che cosa succede.
// Le note e le schermate finiscono in /tmp/tocchi, da dove le raccoglie prove/tocchi.sh.

@MainActor
class Base: XCTestCase {
    var app: XCUIApplication!
    var pacchetto: String { "" }
    static let dove = "/tmp/tocchi"

    override func setUp() async throws {
        continueAfterFailure = true
        try? FileManager.default.createDirectory(atPath: Self.dove, withIntermediateDirectories: true)
    }

    func apri(_ scena: String?, attesa: TimeInterval = 2.5) {
        app = XCUIApplication(bundleIdentifier: pacchetto)
        app.launchArguments = (scena.map { ["-prova", $0] } ?? []) + ["-AppleLanguages", "(it)", "-AppleLocale", "it_IT", "-sentinella"]
        app.launch()
        dormi(attesa)
    }

    func dormi(_ s: TimeInterval) { Thread.sleep(forTimeInterval: s) }

    func scrivi(_ s: String) {
        let u = URL(fileURLWithPath: Self.dove + "/note.txt"), r = Data((s + "\n").utf8)
        if let h = try? FileHandle(forWritingTo: u) { h.seekToEndOfFile(); h.write(r); try? h.close() } else { try? r.write(to: u) }
    }

    /// Una verifica: sì o no, con il suo nome.
    func vedi(_ nome: String, _ ok: Bool) {
        scrivi("\(ok ? "OK " : "NO ") \(type(of: self)) \(nome)")
        if !ok { foto("NO-" + nome.replacingOccurrences(of: " ", with: "_")) }
        XCTAssertTrue(ok, nome)
    }

    func foto(_ nome: String) {
        let u = URL(fileURLWithPath: "\(Self.dove)/\(type(of: self))-\(nome).png")
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: u)
    }

    /// Il bottone che si vede davvero, se ce n'è più d'uno con lo stesso nome.
    func bottone(_ s: String) -> XCUIElement {
        let q = app.buttons.matching(NSPredicate(format: "label == %@", s))
        for i in 0..<min(q.count, 6) where q.element(boundBy: i).isHittable { return q.element(boundBy: i) }
        return q.firstMatch
    }
    func conTesto(_ s: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", s)).firstMatch }
    func bottoneCon(_ s: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", s)).firstMatch }
    func ce(_ e: XCUIElement, _ t: TimeInterval = 3) -> Bool { e.waitForExistence(timeout: t) }
    func via(_ e: XCUIElement, _ t: TimeInterval = 3) -> Bool {
        let fine = Date().addingTimeInterval(t)
        while Date() < fine { if !e.exists { return true }; dormi(0.2) }
        return !e.exists
    }

    func tocca(_ e: XCUIElement, _ nome: String) {
        guard ce(e) else { vedi("trovato " + nome, false); return }
        // sugli schermi piccoli può stare più in basso: si scorre come farebbe una persona
        for _ in 0..<4 where !e.isHittable && e.frame.midY > app.frame.height * 0.86 {
            punto(0.5, 0.7).press(forDuration: 0.02, thenDragTo: punto(0.5, 0.42), withVelocity: .default, thenHoldForDuration: 0.1)
            dormi(0.5)
        }
        if e.isHittable { e.tap() } else { e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
        dormi(0.7)
    }

    func campo(_ s: String) -> XCUIElement {
        let q = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", s))
        for i in 0..<min(q.count, 4) where q.element(boundBy: i).isHittable { return q.element(boundBy: i) }
        return q.firstMatch
    }

    /// Tocca un campo e ci scrive; al primo uso il simulatore mostra una pagina di aiuto sulla tastiera.
    func batti(_ e: XCUIElement, _ t: String) {
        guard ce(e) else { vedi("campo per scrivere " + t.prefix(8), false); return }
        e.tap()
        dormi(0.8)
        for n in ["Continue", "Continua"] where app.buttons[n].exists { app.buttons[n].tap(); dormi(0.5) }
        e.typeText(t)
        dormi(0.3)
    }

    func punto(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
    func trascina(_ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat), veloce: Bool = true) {
        punto(a.0, a.1).press(forDuration: 0.02, thenDragTo: punto(b.0, b.1), withVelocity: veloce ? .fast : .slow, thenHoldForDuration: 0)
        dormi(1.1)
    }

    /// Le domande di iPhone (avvisi, microfono…)
    func permessi() {
        let s = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for n in ["Consenti", "Allow", "OK", "Continua"] where s.buttons[n].exists { s.buttons[n].tap(); dormi(0.6) }
    }
}

final class AgendaTocchi: Base {
    override var pacchetto: String { "it.discosizer.agendamessina" }

    private func data(_ piu: Int) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.dateFormat = "d MMMM yyyy"
        return f.string(from: Calendar.current.date(byAdding: .day, value: piu, to: Date())!)
    }

    private func apriConVolto() {
        // il volto lo manda prove/tocchi.sh ogni due secondi
        dormi(2)
        permessi()
        dormi(4)
        for _ in 0..<6 {
            if bottone("Nuovo").exists, bottone("Nuovo").isHittable { return }
            // se la prima lettura è stata annullata si tocca il segno per riprovare
            let segno = app.buttons.matching(NSPredicate(format: "label == 'Face ID' OR label == 'Touch ID'")).firstMatch
            if segno.exists, segno.isHittable { segno.tap(); dormi(4) }
            trascina((0.92, 0.5), (0.08, 0.5))
            dormi(1)
        }
    }

    func test1AperturaEMemoria() {
        apri(nil, attesa: 1)
        foto("copertina")
        apriConVolto()
        foto("aperta")
        vedi("Face ID e copertina che si apre", ce(bottone("Nuovo"), 4) && bottone("Nuovo").isHittable)
        let nome = "Prova memoria"
        tocca(bottone("Nuovo"), "Nuovo")
        vedi("la scheda del nuovo impegno sale", ce(app.textFields.firstMatch))
        dormi(0.6)
        foto("nuovo-tastiera")
        batti(app.textFields.firstMatch, nome)
        tocca(bottone("Salva"), "Salva")
        dormi(1.2)
        permessi()
        vedi("impegno segnato", ce(conTesto(nome)))
        foto("segnato")
        XCUIDevice.shared.press(.home)
        dormi(1.5)
        app.terminate()
        apri(nil, attesa: 1)
        apriConVolto()
        vedi("dopo la chiusura l'impegno c'è ancora", ce(conTesto(nome), 5))
        foto("riaperta")
        tocca(bottoneCon(nome), "impegno")
        tocca(bottone("Elimina"), "Elimina")
        vedi("impegno eliminato", via(conTesto(nome)))
        tocca(bottone("Chiudi l'agenda"), "logo")
        dormi(1)
        vedi("il logo richiude l'agenda", !bottone("Nuovo").exists || !bottone("Nuovo").isHittable)
        foto("richiusa")
    }

    func test2Impegni() {
        apri("giorno")
        tocca(bottoneCon("Telefonata fornitore"), "impegno delle 16")
        vedi("tocco su un impegno: si apre la scheda", ce(bottone("Elimina")))
        foto("impegno")
        punto(0.5, 0.12).tap()
        vedi("toccando fuori la scheda si chiude", via(bottone("Elimina")))
        app.otherElements["Ore 9"].firstMatch.tap()
        vedi("tocco su un'ora vuota: nuovo impegno", ce(bottone("Salva")))
        batti(app.textFields.firstMatch, "Dentista")
        foto("dentista")
        tocca(bottone("Salva"), "Salva")
        permessi()
        vedi("impegno alle 9", ce(conTesto("Dentista")))
        foto("dentista-segnato")
        tocca(bottone("Nuovo"), "Nuovo")
        trascina((0.5, 0.62), (0.5, 0.99))
        vedi("la scheda si chiude trascinandola giù", via(bottone("Salva")))
        foto("trascinata")
    }

    func test3Sfoglio() {
        apri("giorno")
        vedi("oggi", ce(app.staticTexts[data(0)]))
        trascina((0.85, 0.5), (0.15, 0.5))
        vedi("sfoglio avanti", ce(app.staticTexts[data(1)]))
        trascina((0.15, 0.5), (0.85, 0.5))
        vedi("sfoglio indietro", ce(app.staticTexts[data(0)]))
        let sopra = bottoneCon("Telefonata fornitore")
        sopra.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).press(forDuration: 0.02, thenDragTo: punto(0.95, 0.62), withVelocity: .fast, thenHoldForDuration: 0)
        dormi(1.3)
        foto("indietro")
        vedi("sfoglio che parte da un impegno", ce(app.staticTexts[data(-1)]))
        vedi("sfogliando non si apre l'impegno", !bottone("Salva").exists)
        tocca(bottone("Oggi"), "Oggi")
        dormi(1)
        for _ in 0..<5 { punto(0.85, 0.5).press(forDuration: 0.01, thenDragTo: punto(0.2, 0.5), withVelocity: .fast, thenHoldForDuration: 0) }
        dormi(1.5)
        foto("cinque-pagine")
        vedi("cinque sfogli di fila", ce(app.staticTexts[data(5)]))
        tocca(bottone("Oggi"), "Oggi")
        dormi(1)
        vedi("torna a oggi", ce(app.staticTexts[data(0)]))
        trascina((0.85, 0.5), (0.72, 0.5), veloce: false)
        vedi("sfoglio lasciato a metà: resta sulla pagina", ce(app.staticTexts[data(0)]))
        tocca(bottoneCon("Domani"), "Domani")
        dormi(1)
        vedi("Domani", ce(app.staticTexts[data(1)]))
    }

    func test4Appunti() {
        apri("appunti")
        foto("indice")
        tocca(bottoneCon("Gomme invernali"), "appunto")
        dormi(0.8)
        vedi("appunto aperto", ce(bottone("Condividi")))
        foto("appunto")
        tocca(bottone("Condividi"), "Condividi")
        dormi(2)
        foto("condividi")
        vedi("foglio di condivisione", app.otherElements["ActivityListView"].exists || app.navigationBars["UIActivityContentView"].exists || app.collectionViews.firstMatch.exists)
        trascina((0.5, 0.55), (0.5, 0.99))
        if !bottone("Condividi").isHittable { punto(0.5, 0.08).tap(); dormi(1) }
        punto(0.45, 0.32).tap()
        dormi(1)
        foto("scrittura")
        app.typeText(" prova")
        dormi(0.5)
        foto("scritto")
        vedi("si scrive nell'appunto", conTesto("prova").exists || (app.textViews.firstMatch.value as? String ?? "").contains("prova"))
        tocca(bottone("Fine"), "Fine della scrittura")
        dormi(1)
        vedi("Fine chiude la tastiera", !app.keyboards.firstMatch.exists)
        foto("dopo-scrittura")
        tocca(bottone("Nuovo"), "Nuovo")
        dormi(1.4)
        foto("nuovo-appunto")
    }

    func test5Penna() {
        apri("mano")
        tocca(bottone("Scrivi a mano"), "penna")
        dormi(0.8)
        foto("barra")
        func tratto(_ y: CGFloat) { punto(0.25, y).press(forDuration: 0.02, thenDragTo: punto(0.8, y), withVelocity: .default, thenHoldForDuration: 0); dormi(0.4) }
        tocca(bottone("Rosso"), "Rosso")
        tratto(0.5)
        tocca(bottone("Evidenziatore"), "Evidenziatore")
        foto("evidenziatore")
        tocca(bottone("Giallo"), "Giallo")
        tratto(0.58)
        tocca(bottone("Blu"), "Blu")
        tratto(0.66)
        foto("tratti")
        tocca(bottone("Gomma"), "Gomma")
        punto(0.5, 0.45).press(forDuration: 0.02, thenDragTo: punto(0.5, 0.72), withVelocity: .default, thenHoldForDuration: 0)
        dormi(0.5)
        foto("gomma")
        tocca(bottone("Fine"), "Fine")
        dormi(0.8)
        foto("fine")
        vedi("la barra della penna si chiude", ce(bottone("Scrivi a mano")))
    }

    func test6Rubrica() {
        apri("rubrica")
        tocca(bottone("C D"), "C D")
        dormi(1)
        tocca(bottoneCon("Commercialista"), "contatto")
        vedi("scheda del contatto", ce(bottone("Chiama")))
        foto("contatto")
        tocca(bottone("Modifica"), "Modifica")
        vedi("modifica del contatto", ce(bottone("Salva")))
        foto("modifica")
        tocca(bottone("Salva"), "Salva")
        batti(app.textFields.firstMatch, "pier")
        dormi(1.2)
        foto("cerca")
        vedi("cerca trova Pier", bottoneCon("Pier").exists)
    }

    func test7Impostazioni() {
        apri("impostazioni")
        tocca(bottone("Carta Vergata"), "Vergata")
        dormi(0.6)
        foto("vergata")
        tocca(bottone("Cambia"), "Cambia")
        vedi("tastierino", ce(bottone("5")))
        foto("tastierino")
        for _ in 0..<2 { for c in ["1", "2", "3", "4"] { tocca(bottone(c), "tasto " + c) }; dormi(0.8) }
        vedi("codice cambiato", ce(conTesto("Codice cambiato")))
        foto("codice-cambiato")
        if bottone("Annulla").exists { bottone("Annulla").tap() }
    }

    func test8Assistente() {
        apri("giorno")
        tocca(bottone("Assistente"), "Assistente")
        vedi("assistente aperto", ce(bottone("Invia")))
        batti(campo("Scrivi"), "Cosa ho domani?")
        foto("domanda-tastiera")
        tocca(bottone("Invia"), "Invia")
        dormi(1.5)
        foto("risposta")
        vedi("risponde su domani", conTesto("ssicurazione mezzi").exists)
        batti(campo("Scrivi"), "Segna venerdì alle 15 il notaio")
        tocca(bottone("Invia"), "Invia")
        dormi(1.5)
        foto("segna")
        vedi("segna un impegno", conTesto("notaio").exists)
    }

    func test9Foto() {
        apri("foto")
        foto("album")
        dormi(0.5)
        punto(0.3, 0.35).tap()
        dormi(1.5)
        foto("foto-aperta")
        vedi("si apre la foto", ce(bottone("Chiudi")))
    }
}

final class CucinaTocchi: Base {
    override var pacchetto: String { "it.discosizer.incucina" }

    func test1AperturaEMemoria() {
        apri(nil, attesa: 1.5)
        foto("piatto")
        let p = conTesto("Entra in cucina")
        if ce(p, 5) { dormi(5); p.tap() } else { punto(0.5, 0.5).tap() }
        dormi(5)
        foto("dentro")
        vedi("dal piatto si entra in cucina", ce(bottone("Spesa")) && bottone("Spesa").isHittable)
        tocca(bottone("Spesa"), "Spesa")
        dormi(0.8)
        batti(campo("Aggiungi"), "Capperi\n")
        dormi(1)
        foto("capperi")
        vedi("aggiunto alla spesa", ce(conTesto("Capperi")))
        XCUIDevice.shared.press(.home)
        dormi(1.5)
        app.terminate()
        apri(nil, attesa: 1.5)
        if ce(p, 5) { dormi(5); p.tap() }
        dormi(5)
        tocca(bottone("Spesa"), "Spesa")
        dormi(0.8)
        vedi("dopo la chiusura la spesa c'è ancora", ce(conTesto("Capperi")))
        foto("riaperta")
    }

    func test2Ricette() {
        apri("cucina")
        // un dito che scorre partendo da una ricetta non deve aprirla, nemmeno di sbieco
        for (a, b) in [((0.5, 0.8), (0.02, 0.55)), ((0.5, 0.8), (0.45, 0.5)), ((0.6, 0.5), (0.98, 0.75))] as [((CGFloat, CGFloat), (CGFloat, CGFloat))] {
            trascina(a, b)
            if !bottone("Cucina").isSelected { tocca(bottone("Cucina"), "Cucina") }
        }
        foto("scorsa")
        vedi("scorrendo non si apre nessuna ricetta", !bottone("Apri ricetta").exists)
        tocca(conTesto("Parmigiana"), "parmigiana")
        vedi("scheda del piatto", ce(bottone("Apri ricetta")))
        foto("piatto-scheda")
        tocca(bottone("Spesa"), "Spesa nella scheda")
        foto("manca-in-spesa")
        vedi("quello che manca va nella spesa", via(bottone("Spesa"), 1) || !bottone("Spesa").isHittable)
        tocca(bottone("Apri ricetta"), "Apri ricetta")
        dormi(4)
        foto("web")
        vedi("si apre la pagina della ricetta", app.webViews.firstMatch.exists || app.buttons["Fine"].exists || app.buttons["Done"].exists || app.buttons["Close"].exists || app.buttons["Chiudi"].exists)
    }

    func test3Cerca() {
        apri("cucina")
        batti(campo("Cerca"), "carbonara\n")
        dormi(1.2)
        foto("cerca")
        vedi("cerca la carbonara", conTesto("arbonara").exists)
    }

    func test4Spesa() {
        apri("spesa")
        tocca(bottone("Preso Pomodori"), "Preso Pomodori")
        vedi("si spunta", ce(bottone("Rimetti Pomodori")))
        foto("spuntato")
        tocca(bottone("Uova"), "Uova")
        vedi("un tocco aggiunge i soliti", ce(bottone("Preso Uova")))
        tocca(bottone("Svuota"), "Svuota")
        let annulla = bottone("Annulla")
        let puo = ce(annulla)
        if puo { annulla.tap() }
        vedi("si può annullare", puo)
        vedi("annullato: la lista torna", ce(conTesto("Ricotta salata")))
        let riga = bottone("Preso Pane")
        if ce(riga) {
            let da = riga.coordinate(withNormalizedOffset: CGVector(dx: 6, dy: 0.5))
            // di sbieco: né la riga né il pulsante devono reagire
            da.press(forDuration: 0.02, thenDragTo: punto(0.02, riga.frame.midY / app.frame.height - 0.27), withVelocity: .fast, thenHoldForDuration: 0)
            dormi(1)
            foto("di-sbieco")
            vedi("un dito di sbieco non spunta nulla", bottone("Preso Pane").exists)
            let r = bottone("Preso Pane")
            r.coordinate(withNormalizedOffset: CGVector(dx: 6, dy: 0.5)).press(forDuration: 0.02, thenDragTo: punto(0.02, r.frame.midY / app.frame.height - 0.04), withVelocity: .fast, thenHoldForDuration: 0)
            dormi(1.2)
            foto("riga-tolta")
            vedi("scorrendo a sinistra si toglie", !bottone("Preso Pane").exists && !bottone("Rimetti Pane").exists)
        }
        let latte = bottone("Preso Latte")
        if ce(latte) {
            latte.coordinate(withNormalizedOffset: CGVector(dx: 2.5, dy: 0.5)).press(forDuration: 0.02, thenDragTo: latte.coordinate(withNormalizedOffset: CGVector(dx: 11, dy: 0.5)), withVelocity: .fast, thenHoldForDuration: 0)
            dormi(1.2)
            foto("riga-presa")
            vedi("scorrendo a destra si spunta", bottone("Rimetti Latte").exists)
        }
        let sale = bottone("Preso Ricotta salata")
        if ce(sale) {
            sale.coordinate(withNormalizedOffset: CGVector(dx: 5, dy: 0.5)).press(forDuration: 0.02, thenDragTo: sale.coordinate(withNormalizedOffset: CGVector(dx: 5, dy: -6)), withVelocity: .default, thenHoldForDuration: 0.1)
            dormi(1)
            foto("pagina-scorsa")
            vedi("scorrendo la pagina non si spunta nulla", bottone("Preso Ricotta salata").exists)
        }
    }

    func test5Libro() {
        apri("libro", attesa: 3.5)
        trascina((0.88, 0.5), (0.1, 0.5))
        dormi(0.8)
        foto("aperto")
        vedi("il libro si apre col dito", ce(conTesto("Indice")))
        tocca(bottoneCon("Arancini"), "Arancini nell'indice")
        dormi(2)
        foto("arancini")
        trascina((0.88, 0.5), (0.1, 0.5))
        foto("preparazione")
        vedi("preparazione", ce(conTesto("Preparazione")))
        trascina((0.12, 0.45), (0.88, 0.45))
        vedi("sfogliando non si apre nulla", !bottone("Salva").exists)
        vedi("indietro nel libro", ce(bottoneCon("Spesa")) && conTesto("caciocavallo").exists)
        trascina((0.88, 0.5), (0.1, 0.5))
        tocca(bottone("Modifica"), "Modifica")
        vedi("modulo della ricetta dal libro", ce(bottone("Salva")))
        foto("modulo-dal-libro")
        punto(0.5, 0.08).tap()
        dormi(0.8)
        tocca(bottone("Aggiungi una ricetta"), "Aggiungi una ricetta")
        batti(app.textFields.firstMatch, "Caponata di Sara")
        foto("nuova-ricetta")
        tocca(bottone("Fine"), "Fine sopra la tastiera")
        dormi(0.8)
        vedi("Salva si vede", bottone("Salva").isHittable)
        // il numero delle persone, poi subito Salva senza chiudere la tastiera
        let persone = app.textFields.element(boundBy: 1)
        persone.tap()
        dormi(0.6)
        persone.typeText(XCUIKeyboardKey.delete.rawValue + "6")
        foto("persone")
        if !bottone("Salva").isHittable { tocca(bottone("Fine"), "Fine"); dormi(0.6) }
        tocca(bottone("Salva"), "Salva")
        dormi(2)
        foto("salvata")
        vedi("ricetta nuova nel libro", ce(conTesto("Caponata di Sara")))
        vedi("il numero di persone è rimasto", conTesto("6 persone").exists)
    }

    func test6Sezioni() {
        apri("cucina")
        trascina((0.9, 0.7), (0.1, 0.7))
        vedi("scorrendo si passa a Scanner", bottone("Scanner").isSelected)
        for s in ["Spesa", "Libro", "Impostazioni", "Cucina"] { tocca(bottone(s), s); dormi(0.8); vedi("sezione " + s, bottone(s).isSelected) }
        tocca(bottone("Guida"), "Guida")
        vedi("guida", ce(conTesto("tre tocchi")))
        punto(0.5, 0.1).tap()
        dormi(0.8)
        tocca(bottone("Assistente"), "Assistente")
        tocca(bottone("Come si fa la carbonara?"), "esempio")
        dormi(1.5)
        foto("carbonara")
        vedi("l'assistente risponde", conTesto("guanciale").exists)
    }
}
