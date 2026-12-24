import Foundation
let frigo = ["Latte", "Uova", "Ricotta", "Olive", "Basilico", "Melanzane", "Pomodori", "Parmigiano", "Arance", "Limoni", "Finocchi", "Zucchine"]
func manca(_ p: Piatto) -> [String] { p.ingredienti.filter { !Dispensa.ce($0, in: frigo) } }
func proposte() -> [(Piatto, Int)] {
    Piatto.tutti.map { ($0, manca($0).count) }.filter { $0.1 < $0.0.ingredienti.count && $0.1 <= 4 }
        .sorted { a, b in (a.1, -a.0.ingredienti.count, a.0.minuti) < (b.1, -b.0.ingredienti.count, b.0.minuti) }.prefix(10).map { $0 }
}
var n = 0
for giro in 1...4 {
    let t = Date()
    for _ in 0..<5 { n += proposte().count }
    print("proposte giro \(giro): \(String(format: "%.1f", Date().timeIntervalSince(t) / 5 * 1000)) ms")
}
print(proposte().map { "\($0.0.nome) \($0.1)" })
let spesa = ["Ricotta salata", "Pane", "Latte", "Pomodori", "Caffè", "Uova", "Olio", "Pasta", "Acqua", "Detersivo"]
for giro in 1...3 { let t = Date(); for _ in 0..<20 { for s in spesa { n += Dispensa.reparto(s).count } }; print("reparti giro \(giro): \(String(format: "%.2f", Date().timeIntervalSince(t) / 20 * 1000)) ms") }
let ing = ["400 g di maccheroni", "2 melanzane", "700 g di pomodori", "150 g di ricotta salata", "Basilico", "1 spicchio di aglio", "Olio"]
for giro in 1...2 { let t = Date(); for _ in 0..<20 { for s in ing { n += Dispensa.nome(s).count } }; print("nomi giro \(giro): \(String(format: "%.2f", Date().timeIntervalSince(t) / 20 * 1000)) ms") }
