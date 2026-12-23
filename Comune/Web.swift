import SafariServices
import SwiftUI

/// Una pagina web dentro l'app, con il browser di Apple.
struct Navigatore: UIViewControllerRepresentable {
    let url: URL
    let tinta: UIColor

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let c = SFSafariViewController(url: url)
        c.preferredControlTintColor = tinta
        c.dismissButtonStyle = .close
        return c
    }

    func updateUIViewController(_ c: SFSafariViewController, context: Context) {}
}
