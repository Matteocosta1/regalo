import AVFoundation
import Observation
import Speech
import SwiftUI

/// Accendere e spegnere l'audio del telefono è lento: si fa su un filo a parte, così le animazioni non si fermano.
@MainActor
enum Suono {
    nonisolated static let coda = DispatchQueue(label: "suono", qos: .userInitiated)
    /// Quanti stanno usando l'audio: chi parla e chi ascolta.
    private static var usi = 0
    private static var rilascio: Task<Void, Never>?

    static func perParlare() async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            coda.async {
                let s = AVAudioSession.sharedInstance()
                try? s.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
                try? s.setActive(true)
                c.resume()
            }
        }
    }

    static func prendi() {
        usi += 1
        rilascio?.cancel()
    }

    /// Finito di parlare o di ascoltare: la musica delle altre app torna al suo volume, se intanto non è ripartito nulla.
    static func lascia() {
        usi = max(0, usi - 1)
        guard usi == 0 else { return }
        rilascio?.cancel()
        rilascio = Task {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled, usi == 0 else { return }
            coda.async { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        }
    }
}

/// La voce di Apple: la migliore italiana presente sul telefono (Premium, poi Migliorata, poi quella di base).
@MainActor
@Observable
final class Voce: NSObject {
    static let comune = Voce()

    private(set) var parla = false
    private(set) var nome = ""
    @ObservationIgnored private let sintesi = AVSpeechSynthesizer()
    @ObservationIgnored private var scelta: AVSpeechSynthesisVoice?
    @ObservationIgnored private var cerca: Task<Void, Never>?
    @ObservationIgnored private var ancora = false
    @ObservationIgnored private var dopo: (() -> Void)?
    @ObservationIgnored private var attuale: AVSpeechUtterance?

    override init() {
        super.init()
        sintesi.delegate = self
        scegli()
        NotificationCenter.default.addObserver(forName: AVSpeechSynthesizer.availableVoicesDidChangeNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in Voce.comune.scegli() }
        }
    }

    nonisolated private static let elenco = DispatchQueue(label: "voci", qos: .userInitiated)

    /// Cerca la voce migliore. Leggere l'elenco delle voci è lento: lo si fa lontano dallo schermo, e mai due volte insieme,
    /// perché due letture nello stesso momento possono bloccarsi a vicenda.
    func scegli() {
        guard cerca == nil else { ancora = true; return }
        cerca = Task {
            repeat {
                ancora = false
                let m = await withCheckedContinuation { c in Voce.elenco.async { c.resume(returning: Voce.migliore()) } }
                scelta = m?.voce
                if nome != m?.nome ?? "" { nome = m?.nome ?? "" }
            } while ancora
            cerca = nil
        }
    }

    /// La voce per la prossima frase: se l'elenco tarda troppo si parla con quella italiana di base.
    private func pronta() async -> AVSpeechSynthesisVoice? {
        for _ in 0..<60 where scelta == nil && cerca != nil { try? await Task.sleep(for: .milliseconds(50)) }
        return scelta ?? AVSpeechSynthesisVoice(language: "it-IT")
    }

    private struct Trovata: @unchecked Sendable { let voce: AVSpeechSynthesisVoice; let nome: String }

    /// Fra le voci della stessa qualità, prima quelle che Apple ha fatto più naturali in italiano.
    nonisolated private static func migliore() -> Trovata? {
        let ordine = ["federica", "emma", "alice", "luca", "paola"]
        func punti(_ v: AVSpeechSynthesisVoice) -> Int {
            let q = v.quality == .premium ? 200 : v.quality == .enhanced ? 100 : 0
            let n = v.name.lowercased()
            let i = ordine.firstIndex { n.hasPrefix($0) } ?? ordine.count
            // le voci di fantasia (Eloquence) restano ultime
            return q - i - (v.identifier.contains("eloquence") ? 90 : 0)
        }
        #if DEBUG
        Prova.nota("leggo le voci")
        defer { Prova.nota("voci lette") }
        #endif
        let italiane = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "it-IT" }
        guard let s = italiane.max(by: { punti($0) < punti($1) }) ?? AVSpeechSynthesisVoice(language: "it-IT") else { return nil }
        let pulito = s.name.components(separatedBy: " (").first ?? s.name
        return Trovata(voce: s, nome: pulito + (s.quality == .premium ? " Premium" : s.quality == .enhanced ? " Migliorata" : ""))
    }

    func di(_ testo: String, poi: (() -> Void)? = nil) {
        zitta()
        guard !testo.isEmpty else { poi?(); return }
        let u = AVSpeechUtterance(string: testo)
        u.rate = AVSpeechUtteranceDefaultSpeechRate
        u.preUtteranceDelay = 0.05
        dopo = poi
        parla = true
        attuale = u
        Suono.prendi()
        Task {
            let v = await pronta()
            guard attuale === u else { return }
            await Suono.perParlare()
            // nel frattempo può essere stata zittita, o avere un'altra frase da dire
            guard attuale === u else { return }
            u.voice = v
            sintesi.speak(u)
        }
    }

    func zitta() {
        dopo = nil
        guard attuale != nil else { return }
        attuale = nil
        parla = false
        if sintesi.isSpeaking { sintesi.stopSpeaking(at: .immediate) }
        Suono.lascia()
    }

    fileprivate func finita(_ id: ObjectIdentifier) {
        guard let u = attuale, ObjectIdentifier(u) == id else { return }
        attuale = nil
        parla = false
        let d = dopo
        dopo = nil
        Suono.lascia()
        d?()
    }
}

extension Voce: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in Voce.comune.finita(id) }
    }
}

/// L'ascolto: trasforma in testo quello che si dice e si ferma da solo quando si smette di parlare.
@MainActor
@Observable
final class Ascolto {
    private(set) var attivo = false
    private(set) var testo = ""
    /// Volume della voce, da 0 a 1, per muovere le barre
    private(set) var livello: CGFloat = 0

    @ObservationIgnored private lazy var riconoscitore = SFSpeechRecognizer(locale: Locale(identifier: "it-IT"))
    @ObservationIgnored private var presa: Presa?
    @ObservationIgnored private var compito: SFSpeechRecognitionTask?
    @ObservationIgnored private var sveglia: Task<Void, Never>?
    @ObservationIgnored private var fine: ((String) -> Void)?
    @ObservationIgnored private var turno = 0
    @ObservationIgnored private var pausa: Double = 1.4

    /// Microfono e trascrizione: li usa solo il filo dell'audio.
    private struct Presa: @unchecked Sendable {
        let motore = AVAudioEngine()
        let richiesta = SFSpeechAudioBufferRecognitionRequest()
    }

    nonisolated static func permesso() async -> Bool {
        let voce: Bool = await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { s in c.resume(returning: s == .authorized) }
        }
        guard voce else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    /// `pausa`: secondi di silenzio dopo cui la frase è finita. `attesa`: quanto aspettare se nessuno parla.
    /// Torna false solo se il microfono o la trascrizione non si possono usare.
    func inizia(pausa: Double = 1.4, attesa: Double = 7, fine: @escaping (String) -> Void) async -> Bool {
        ferma()
        turno += 1
        let mio = turno
        let ok = await Self.permesso()
        // chiuso mentre si aspettava: non è un guasto
        guard mio == turno else { return true }
        guard ok, let r = riconoscitore, r.isAvailable else { return false }
        Voce.comune.zitta()
        Suono.prendi()
        let p = Presa()
        p.richiesta.shouldReportPartialResults = true
        p.richiesta.taskHint = .dictation
        p.richiesta.addsPunctuation = true
        let partito = await Self.accendi(p) { [weak self] v in Task { @MainActor in self?.suona(v, mio) } }
        guard mio == turno else {
            Self.spegni(p)
            Suono.lascia()
            return true
        }
        guard partito else { Suono.lascia(); return false }
        self.pausa = pausa
        self.fine = fine
        presa = p
        testo = ""
        attivo = true
        compito = Self.riconosci(r, p.richiesta) { [weak self] t, ultimo, errore in
            Task { @MainActor in self?.arrivato(t, ultimo: ultimo, errore: errore, mio) }
        }
        punta(attesa)
        return true
    }

    /// Chiude l'ascolto e consegna quello che ha capito.
    func concludi() {
        guard attivo else { return }
        let t = testo.pulita, f = fine
        ferma()
        f?(t)
    }

    /// Chiude l'ascolto senza consegnare niente.
    func ferma() {
        turno += 1
        sveglia?.cancel()
        sveglia = nil
        fine = nil
        compito?.cancel()
        compito = nil
        if let p = presa {
            presa = nil
            Self.spegni(p)
            Suono.lascia()
        }
        if attivo { attivo = false }
        if livello != 0 { livello = 0 }
    }

    private func punta(_ secondi: Double) {
        sveglia?.cancel()
        let mio = turno
        sveglia = Task { [weak self] in
            try? await Task.sleep(for: .seconds(secondi))
            guard !Task.isCancelled, let self, mio == self.turno else { return }
            self.concludi()
        }
    }

    private func suona(_ v: Float, _ t: Int) {
        guard t == turno, attivo else { return }
        livello = livello * 0.6 + CGFloat(v) * 0.4
    }

    private func arrivato(_ t: String?, ultimo: Bool, errore: Bool, _ n: Int) {
        guard n == turno, attivo else { return }
        if let t, !t.isEmpty, t != testo {
            testo = t
            punta(pausa)
        }
        if ultimo || errore { concludi() }
    }

    // Da qui in giù si lavora sul filo dell'audio, mai su quello dello schermo.
    nonisolated private static func accendi(_ p: Presa, livello: @escaping @Sendable (Float) -> Void) async -> Bool {
        await withCheckedContinuation { c in
            Suono.coda.async {
                let s = AVAudioSession.sharedInstance()
                do {
                    try s.setCategory(.playAndRecord, mode: .default, options: [.duckOthers, .defaultToSpeaker, .allowBluetoothHFP])
                    // altrimenti, col microfono acceso, il telefono smette di vibrare
                    try? s.setAllowHapticsAndSystemSoundsDuringRecording(true)
                    try s.setActive(true, options: .notifyOthersOnDeactivation)
                } catch {
                    c.resume(returning: false)
                    return
                }
                c.resume(returning: collega(p.motore, a: p.richiesta, livello: livello))
            }
        }
    }

    nonisolated private static func spegni(_ p: Presa) {
        Suono.coda.async {
            p.motore.inputNode.removeTap(onBus: 0)
            p.motore.stop()
            p.richiesta.endAudio()
        }
    }

    nonisolated private static func collega(_ m: AVAudioEngine, a req: SFSpeechAudioBufferRecognitionRequest, livello: @escaping @Sendable (Float) -> Void) -> Bool {
        let ingresso = m.inputNode
        let formato = ingresso.outputFormat(forBus: 0)
        guard formato.sampleRate > 0, formato.channelCount > 0 else { return false }
        ingresso.installTap(onBus: 0, bufferSize: 2048, format: formato) { buffer, _ in
            req.append(buffer)
            guard let c = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
            var somma: Float = 0
            let n = Int(buffer.frameLength)
            for i in stride(from: 0, to: n, by: 4) { somma += c[i] * c[i] }
            let db = 10 * log10(max(1e-7, somma / Float(n / 4 + 1)))
            livello(max(0, min(1, (db + 50) / 38)))
        }
        m.prepare()
        do { try m.start() } catch { ingresso.removeTap(onBus: 0); return false }
        return true
    }

    nonisolated private static func riconosci(_ r: SFSpeechRecognizer, _ req: SFSpeechAudioBufferRecognitionRequest,
                                              _ arriva: @escaping @Sendable (String?, Bool, Bool) -> Void) -> SFSpeechRecognitionTask {
        r.recognitionTask(with: req) { risultato, errore in
            arriva(risultato?.bestTranscription.formattedString, risultato?.isFinal ?? false, errore != nil)
        }
    }
}
