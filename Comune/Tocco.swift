import UIKit
import CoreHaptics

/// La vibrazione: un colpo leggero a ogni pagina girata e a ogni scelta.
@MainActor
enum Tocco {
    static var acceso = true
    private static let pagina = UIImpactFeedbackGenerator(style: .medium)
    private static let scelta = UIImpactFeedbackGenerator(style: .light)

    /// Sveglia il motore prima del gesto, così il colpo arriva senza ritardo.
    static func prepara() {
        guard acceso else { return }
        pagina.prepare()
    }

    static func gira() {
        guard acceso else { return }
        pagina.impactOccurred(intensity: 0.75)
    }

    static func lieve() {
        guard acceso else { return }
        scelta.impactOccurred(intensity: 0.8)
    }

    static func errore() {
        guard acceso else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}
