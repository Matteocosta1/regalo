import Foundation

// Prova delle frasi dell'agenda: si compila da sola sul Mac di GitHub, senza l'app.
struct Impegno { var giorno: String; var ora: String; var titolo: String; var avviso: Int; var minuti: Int { (Int(ora.prefix(2)) ?? 0) * 60 + (Int(ora.suffix(2)) ?? 0) } }

let oggi = "2026-12-23" // mercoledì
func s(_ g: String, _ o: String, _ t: String) -> Frasario.Comando { .segna(giorno: g, ora: o, titolo: t) }
let prove: [(String, Frasario.Comando)] = [
    ("Segna giovedì alle 10 il commercialista", s("2026-12-24", "10:00", "Commercialista")),
    ("Segna domani alle 15 e 30 il gommista.", s("2026-12-24", "15:30", "Gommista")),
    ("segna domani alle 15:30 dal dentista", s("2026-12-24", "15:30", "Dal dentista")),
    ("Ricordami dopodomani alle 8 di chiamare Carla", s("2026-12-25", "08:00", "Chiamare Carla")),
    ("ricordami di chiamare Carla", s("2026-12-23", "09:00", "Chiamare Carla")),
    ("Metti mercoledì alle 11 riunione", s("2026-12-30", "11:00", "Riunione")),
    ("Segna il 28 alle 9 la revisione", s("2026-12-28", "09:00", "Revisione")),
    ("Segna il 3 gennaio alle 16 il pranzo con Pier", s("2027-01-03", "16:00", "Pranzo con Pier")),
    ("Segna il 5 alle 4 la telefonata", s("2027-01-05", "16:00", "Telefonata")),
    ("Aggiungi venerdì a mezzogiorno pranzo con Matteo", s("2026-12-25", "12:00", "Pranzo con Matteo")),
    ("Fissa lunedi alle dieci e mezza la banca", s("2026-12-28", "10:30", "Banca")),
    ("Segna stasera alle 8 la cena", s("2026-12-23", "20:00", "Cena")),
    ("Segna alle 7 di sera la partita", s("2026-12-23", "19:00", "Partita")),
    ("Segna tra due giorni alle 9 l'assicurazione", s("2026-12-25", "09:00", "Assicurazione")),
    ("Segna fra una settimana alle 12 il notaio", s("2026-12-30", "12:00", "Notaio")),
    ("Segna alle 10 e un quarto il tecnico in agenda", s("2026-12-23", "10:15", "Tecnico")),
    ("Segna", .segnaVuoto),
    ("Leggi la giornata", .leggi(giorno: oggi, nome: "oggi")),
    ("Cosa ho domani?", .leggi(giorno: "2026-12-24", nome: "domani")),
    ("Che impegni ho venerdì?", .leggi(giorno: "2026-12-25", nome: "venerdì 25")),
    ("Numero dell'officina", .numero("Numero dell'officina")),
    ("Che cos'è questo?", .foto(0)),
    ("Traduci questo foglio", .foto(3)),
    ("Raccontami una barzelletta", .altro),
]
var male = 0
for (f, atteso) in prove {
    let r = Frasario.capisci(f, oggi: oggi)
    if r != atteso { male += 1; print("DIVERSO «\(f)»\n   atteso \(atteso)\n   avuto  \(r)") }
}
print("frasi: \(prove.count - male) giuste su \(prove.count)")
let l = [Impegno(giorno: oggi, ora: "08:30", titolo: "Riunione ufficio traffico", avviso: 0), Impegno(giorno: oggi, ora: "11:00", titolo: "Banca", avviso: 0), Impegno(giorno: oggi, ora: "11:30", titolo: "Officina, revisione bilico", avviso: 0)]
print(Frasario.leggi(l, "oggi"))
print(Frasario.leggi([], "domani"))
