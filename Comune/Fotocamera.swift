import AVFoundation
import Observation
import SwiftUI

/// La macchina fotografica: anteprima, scatto e codici a barre.
@MainActor
@Observable
final class Obiettivo {
    enum Stato { case spento, pronto, negato, assente }
    private(set) var stato: Stato = .spento
    @ObservationIgnored fileprivate let motore = MotoreCamera()

    func accendi(codici: ((String) -> Void)? = nil) async {
        #if targetEnvironment(simulator)
        stato = .assente
        #else
        let ok = AVCaptureDevice.authorizationStatus(for: .video) == .authorized ? true : await AVCaptureDevice.requestAccess(for: .video)
        guard ok else { stato = .negato; return }
        let partita = await motore.accendi { c in Task { @MainActor in codici?(c) } }
        // chiusa mentre si accendeva: non deve restare accesa
        guard !Task.isCancelled else { motore.spegni(); return }
        stato = partita ? .pronto : .assente
        #endif
    }

    func spegni() {
        motore.spegni()
        stato = .spento
    }

    func scatta() async -> UIImage? {
        guard stato == .pronto else { return nil }
        return await motore.scatta()
    }

    func ingrandisci(_ k: CGFloat, da: CGFloat) { motore.ingrandisci(k, da: da) }
    var zoom: CGFloat { motore.zoom }
    func fuoco(_ p: CGPoint) { motore.fuoco(p) }
}

/// Il lavoro vero gira su una coda sua, lontano dal filo che disegna lo schermo.
nonisolated final class MotoreCamera: NSObject, @unchecked Sendable, AVCapturePhotoCaptureDelegate, AVCaptureMetadataOutputObjectsDelegate {
    let sessione = AVCaptureSession()
    private let coda = DispatchQueue(label: "fotocamera", qos: .userInitiated)
    private let uscita = AVCapturePhotoOutput()
    private let codici = AVCaptureMetadataOutput()
    private var macchina: AVCaptureDevice?
    private var fatta = false
    private var letto: (@Sendable (String) -> Void)?
    private var attesa: CheckedContinuation<UIImage?, Never>?

    func accendi(_ letto: @escaping @Sendable (String) -> Void) async -> Bool {
        await withCheckedContinuation { c in
            coda.async {
                self.letto = letto
                if !self.fatta { self.fatta = self.prepara() }
                if self.fatta, !self.sessione.isRunning { self.sessione.startRunning() }
                c.resume(returning: self.fatta)
            }
        }
    }

    func spegni() {
        coda.async {
            self.letto = nil
            if self.sessione.isRunning { self.sessione.stopRunning() }
        }
    }

    private func prepara() -> Bool {
        let tipi: [AVCaptureDevice.DeviceType] = [.builtInTripleCamera, .builtInDualWideCamera, .builtInWideAngleCamera]
        guard let d = AVCaptureDevice.DiscoverySession(deviceTypes: tipi, mediaType: .video, position: .back).devices.first,
              let i = try? AVCaptureDeviceInput(device: d) else { return false }
        sessione.beginConfiguration()
        defer { sessione.commitConfiguration() }
        sessione.sessionPreset = .photo
        guard sessione.canAddInput(i), sessione.canAddOutput(uscita) else { return false }
        sessione.addInput(i)
        sessione.addOutput(uscita)
        uscita.maxPhotoQualityPrioritization = .balanced
        if sessione.canAddOutput(codici) {
            sessione.addOutput(codici)
            codici.setMetadataObjectsDelegate(self, queue: coda)
            let voluti: [AVMetadataObject.ObjectType] = [.ean13, .ean8, .upce]
            codici.metadataObjectTypes = voluti.filter { codici.availableMetadataObjectTypes.contains($0) }
        }
        macchina = d
        if (try? d.lockForConfiguration()) != nil {
            // con più obiettivi si parte dall'1x: da vicino il telefono passa da solo al macro
            if let k = d.virtualDeviceSwitchOverVideoZoomFactors.first { d.videoZoomFactor = CGFloat(truncating: k) }
            if d.isFocusModeSupported(.continuousAutoFocus) { d.focusMode = .continuousAutoFocus }
            d.unlockForConfiguration()
        }
        return true
    }

    var zoom: CGFloat { macchina?.videoZoomFactor ?? 1 }

    func ingrandisci(_ k: CGFloat, da: CGFloat) {
        coda.async {
            guard let d = self.macchina, (try? d.lockForConfiguration()) != nil else { return }
            d.videoZoomFactor = max(d.minAvailableVideoZoomFactor, min(min(12, d.maxAvailableVideoZoomFactor), da * k))
            d.unlockForConfiguration()
        }
    }

    func fuoco(_ p: CGPoint) {
        coda.async {
            guard let d = self.macchina, d.isFocusPointOfInterestSupported, (try? d.lockForConfiguration()) != nil else { return }
            d.focusPointOfInterest = p
            d.focusMode = .continuousAutoFocus
            if d.isExposurePointOfInterestSupported { d.exposurePointOfInterest = p; d.exposureMode = .continuousAutoExposure }
            d.unlockForConfiguration()
        }
    }

    func scatta() async -> UIImage? {
        await withCheckedContinuation { c in
            coda.async {
                guard self.fatta, self.sessione.isRunning, self.attesa == nil else { c.resume(returning: nil); return }
                self.attesa = c
                let s = AVCapturePhotoSettings()
                s.photoQualityPrioritization = .balanced
                if self.uscita.supportedFlashModes.contains(.auto) { s.flashMode = .auto }
                self.uscita.capturePhoto(with: s, delegate: self)
            }
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let i = photo.fileDataRepresentation().flatMap { UIImage(data: $0) }
        coda.async {
            self.attesa?.resume(returning: i)
            self.attesa = nil
        }
    }

    /// Arriva sempre per ultima, anche quando lo scatto non riesce: nessuno resta ad aspettare.
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        coda.async {
            self.attesa?.resume(returning: nil)
            self.attesa = nil
        }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput oggetti: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard let c = oggetti.compactMap({ ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }).first else { return }
        letto?(c)
    }
}

/// Quello che vede la macchina, a tutto riquadro.
struct Anteprima: UIViewRepresentable {
    let obiettivo: Obiettivo

    final class Vetro: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var strato: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
        weak var obiettivo: Obiettivo?
        private var inizio: CGFloat = 1

        @objc func pizzica(_ g: UIPinchGestureRecognizer) {
            if g.state == .began { inizio = obiettivo?.zoom ?? 1 }
            obiettivo?.ingrandisci(g.scale, da: inizio)
        }

        @objc func tocca(_ g: UITapGestureRecognizer) {
            obiettivo?.fuoco(strato.captureDevicePointConverted(fromLayerPoint: g.location(in: self)))
        }
    }

    func makeUIView(context: Context) -> Vetro {
        let v = Vetro()
        v.backgroundColor = .clear
        v.obiettivo = obiettivo
        v.strato.session = obiettivo.motore.sessione
        v.strato.videoGravity = .resizeAspectFill
        v.addGestureRecognizer(UIPinchGestureRecognizer(target: v, action: #selector(Vetro.pizzica(_:))))
        v.addGestureRecognizer(UITapGestureRecognizer(target: v, action: #selector(Vetro.tocca(_:))))
        return v
    }

    func updateUIView(_ v: Vetro, context: Context) {}
}

extension UIImage {
    /// La foto appena scattata, ritagliata e pronta: il lavoro si fa lontano dallo schermo.
    func ritaglio(_ proporzione: CGFloat) async -> UIImage { await Task.detached(priority: .userInitiated) { self.ritagliata(proporzione) }.value }

    /// Tiene la parte centrale con le proporzioni del riquadro: quello che si vedeva è quello che resta.
    private func ritagliata(_ proporzione: CGFloat) -> UIImage {
        let i = Fototeca.ridotta(self, lato: 3000)
        guard let c = i.cgImage, proporzione > 0 else { return self }
        let w = CGFloat(c.width), h = CGFloat(c.height)
        var r = CGRect(x: 0, y: 0, width: w, height: h)
        if w / h > proporzione { r.size.width = h * proporzione; r.origin.x = (w - r.width) / 2 } else { r.size.height = w / proporzione; r.origin.y = (h - r.height) / 2 }
        guard let t = c.cropping(to: r.integral) else { return self }
        return UIImage(cgImage: t, scale: 1, orientation: .up)
    }
}
