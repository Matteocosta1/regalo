import AVFoundation
import Observation
import Speech
import SwiftUI

/// La voce di Apple: la migliore italiana presente sul telefono (Premium, poi Migliorata, poi quella di base).
@MainActor
@Observable
final class Voce: NSObject {
    static let comune = Voce()

    private(set) var parla = false
    private(set) var nome = ""
    @ObservationIgnored private let sintesi = AVSpeechSynthesizer()
    @ObservationIgnored private var scelta: AVSpeechSynthesisVoice?
    @ObservationIgnored private var dopo: (() -> Void)?
    @ObservationIgnored private var attuale: ObjectIdentifier?

    override init() {
        super.init()
        sintesi.delegate = self
        scegli()
        NotificationCenter.default.addObserver(forName: AVSpeechSynthesizer.availableVoicesDidChangeNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in Voce.comune.scegli() }
        }
    }

    /// Fra le voci della stessa qualità, prima quelle che Apple ha fatto più naturali in italiano.
    func scegli() {
        let ordine = ["federica", "emma", "alice", "luca", "paola"]
        func punti(_ v: AVSpeechSynthesisVoice) -> Int {
            let q = v.quality == .premium ? 200 : v.quality == .enhanced ? 100 : 0
            let n = v.name.lowercased()
            let i = ordine.firstIndex { n.hasPrefix($0) } ?? ordine.count
            // le voci di fantasia (Eloquence) restano ultime
            return q - i - (v.identifier.contains("eloquence") ? 90 : 0)
        }
        let italiane = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "it-IT" }
        scelta = italiane.max { punti($0) < punti($1) } ?? AVSpeechSynthesisVoice(language: "it-IT")
        guard let s = scelta else { nome = ""; return }
        let pulito = s.name.components(separatedBy: " (").first ?? s.name
        nome = pulito + (s.quality == .premium ? " Premium" : s.quality == .enhanced ? " Migliorata" : "")
    }

    func di(_ testo: String, poi: (() -> Void)? = nil) {
        zitta()
        guard !testo.isEmpty else { poi?(); return }
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? s.setActive(true)
        let u = AVSpeechUtterance(string: testo)
        u.voice = scelta
        u.rate = AVSpeechUtteranceDefaultSpeechRate * 1.0
        u.preUtteranceDelay = 0.05
        dopo = poi
        parla = true
        attuale = ObjectIdentifier(u)
        sintesi.speak(u)
    }

    func zitta() {
        dopo = nil
        attuale = nil
        parla = false
        if sintesi.isSpeaking { sintesi.stopSpeaking(at: .immediate) }
    }

    fileprivate func finita(_ id: ObjectIdentifier) {
        guard id == attuale else { return }
        attuale = nil
        parla = false
        let d = dopo
        dopo = nil
        if let d { d() } else { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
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
    @ObservationIgnored private var motore: AVAudioEngine?
    @ObservationIgnored private var richiesta: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var compito: SFSpeechRecognitionTask?
    @ObservationIgnored private var sveglia: Task<Void, Never>?
    @ObservationIgnored private var fine: ((String) -> Void)?
    @ObservationIgnored private var turno = 0
    @ObservationIgnored private var pausa: Double = 1.4

    static func permesso() async -> Bool {
        let voce: Bool = await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { s in c.resume(returning: s == .authorized) }
        }
        guard voce else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    /// `pausa`: secondi di silenzio dopo cui la frase è finita. `attesa`: quanto aspettare se nessuno parla.
    func inizia(pausa: Double = 1.4, attesa: Double = 7, fine: @escaping (String) -> Void) async -> Bool {
        ferma()
        turno += 1
        let mio = turno
        guard await Self.permesso(), mio == turno, let r = riconoscitore, r.isAvailable else { return false }
        Voce.comune.zitta()
        let s = AVAudioSession.sharedInstance()
        do {
            try s.setCategory(.playAndRecord, mode: .default, options: [.duckOthers, .defaultToSpeaker, .allowBluetoothHFP])
            try s.setActive(true, options: .notifyOthersOnDeactivation)
        } catch { return false }
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.taskHint = .dictation
        req.addsPunctuation = true
        let m = AVAudioEngine()
        guard Self.collega(m, a: req, livello: { [weak self] v in Task { @MainActor in self?.suona(v, mio) } }) else { return false }
        self.pausa = pausa
        self.fine = fine
        motore = m
        richiesta = req
        testo = ""
        attivo = true
        compito = Self.riconosci(r, req) { [weak self] t, ultimo, errore in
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
        motore?.inputNode.removeTap(onBus: 0)
        motore?.stop()
        motore = nil
        richiesta?.endAudio()
        richiesta = nil
        compito?.cancel()
        compito = nil
        attivo = false
        livello = 0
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

    // Queste due girano sul filo dell'audio: restano fuori dal filo principale.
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
