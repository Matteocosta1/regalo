// Servizio delle due app: riconosce le foto e risponde alle domande libere.
// Ogni app ha la SUA chiave Anthropic e il SUO limite al giorno, così la spesa resta separata.
// Segreti da impostare su Supabase: CHIAVE_AGENDA, CHIAVE_CUCINA, GETTONE_AGENDA, GETTONE_CUCINA.
import { createClient } from "npm:@supabase/supabase-js@2";

const MODELLO = Deno.env.get("MODELLO") ?? "claude-haiku-5-5";
const LIMITE = Number(Deno.env.get("LIMITE_GIORNO") ?? "60");

type App = "agenda" | "cucina";
const PERMESSI: Record<App, string[]> = { agenda: ["riconosci", "trascrivi", "chiedi"], cucina: ["frigo", "chiedi"] };

const risposta = (c: unknown, stato = 200) => new Response(JSON.stringify(c), { status: stato, headers: { "content-type": "application/json; charset=utf-8" } });

/** Confronto a tempo costante: il gettone non si indovina a tentativi. */
async function uguali(a: string, b: string) {
  const e = new TextEncoder(), [x, y] = await Promise.all([a, b].map((s) => crypto.subtle.digest("SHA-256", e.encode(s))));
  const p = new Uint8Array(x), q = new Uint8Array(y);
  let d = 0;
  for (let i = 0; i < p.length; i++) d |= p[i] ^ q[i];
  return d === 0 && b.length > 0;
}

async function chi(r: Request): Promise<App | null> {
  const g = r.headers.get("x-regalo") ?? "";
  if (await uguali(g, Deno.env.get("GETTONE_AGENDA") ?? "")) return "agenda";
  if (await uguali(g, Deno.env.get("GETTONE_CUCINA") ?? "")) return "cucina";
  return null;
}

const COMPITI: Record<string, { sistema: string; schema: Record<string, unknown>; massimo: number }> = {
  riconosci: {
    sistema: "Riconosci l'oggetto principale della foto per una persona anziana italiana che lavora nei trasporti. Rispondi in italiano. Scrivi solo quello che si vede o che sai con certezza: se leggi sigle, misure o marche riportale esatte; se non sei sicuro del modello dillo nel nome in modo generico. Mai prezzi inventati.",
    schema: {
      type: "object", required: ["nome", "dati", "ricerca", "frase"],
      properties: {
        nome: { type: "string", description: "Nome breve dell'oggetto, massimo 5 parole" },
        dati: { type: "array", maxItems: 4, description: "Da 0 a 4 dettagli utili e certi", items: { type: "object", required: ["nome", "valore"], properties: { nome: { type: "string" }, valore: { type: "string" } } } },
        ricerca: { type: "string", description: "Le parole migliori da cercare su Google per trovare questo oggetto e il suo prezzo" },
        frase: { type: "string", description: "Una o due frasi brevi da dire a voce, dando del Lei" },
      },
    }, massimo: 500,
  },
  trascrivi: {
    sistema: "Trascrivi esattamente il testo scritto a mano o stampato nella foto, mantenendo gli a capo. Non aggiungere commenti e non correggere i nomi. Dove una parola non si legge scrivi […].",
    schema: { type: "object", required: ["testo"], properties: { testo: { type: "string" } } }, massimo: 1500,
  },
  frigo: {
    sistema: "Guarda la foto di un frigorifero o di una dispensa ed elenca gli alimenti che si vedono, in italiano, con il nome comune usato nelle ricette (Pomodori, Uova, Latte, Petto di pollo…), senza marche e senza quantità, al plurale quando sono più di uno. Solo quello che riconosci con sicurezza: niente ipotesi sui contenitori chiusi. Per ognuno indica il centro in percentuale della foto: x da sinistra, y dall'alto.",
    schema: {
      type: "object", required: ["prodotti"],
      properties: { prodotti: { type: "array", maxItems: 30, items: { type: "object", required: ["nome", "x", "y"], properties: { nome: { type: "string" }, x: { type: "number", minimum: 0, maximum: 100 }, y: { type: "number", minimum: 0, maximum: 100 } } } } },
    }, massimo: 1200,
  },
};

const VOCE: Record<App, string> = {
  agenda: "Sei l'assistente vocale dell'agenda personale di un signore italiano. Dai sempre del Lei. Rispondi in una o due frasi brevi, da leggere a voce: niente elenchi, niente simboli. Usa gli impegni che trovi nel contesto. Se non sai una cosa dillo. L'agenda sa segnare impegni, leggere la giornata, trovare i numeri in rubrica e usare la fotocamera: se chiede una di queste cose digli la frase da usare, per esempio «segna giovedì alle 10 il commercialista».",
  cucina: "Sei l'assistente di cucina di una signora siciliana. Dai sempre del Lei. Rispondi in una, due o al massimo tre frasi brevi, da leggere a voce: niente elenchi, niente simboli. Consiglia piatti italiani, prima quelli che si possono fare con quello che ha in frigo, e regola le dosi sul numero di persone. Se la domanda riguarda allergie, conservazione dubbia o salute, sii prudente e suggerisci di chiedere al medico. Se non sai una cosa dillo.",
};

async function modello(app: App, corpo: Record<string, unknown>) {
  const r = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST", signal: AbortSignal.timeout(28000),
    headers: { "content-type": "application/json", "anthropic-version": "2023-06-01", "x-api-key": Deno.env.get(app === "agenda" ? "CHIAVE_AGENDA" : "CHIAVE_CUCINA") ?? "" },
    body: JSON.stringify({ model: MODELLO, ...corpo }),
  });
  if (!r.ok) { console.error("modello", r.status, (await r.text()).slice(0, 300)); throw new Error("modello " + r.status); }
  return await r.json();
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return risposta({ errore: "metodo" }, 405);
  const app = await chi(req);
  if (!app) return risposta({ errore: "accesso" }, 401);
  if (Number(req.headers.get("content-length") ?? 0) > 3_500_000) return risposta({ errore: "foto troppo grande" }, 413);
  let c: Record<string, string>;
  try { c = await req.json(); } catch { return risposta({ errore: "richiesta" }, 400); }
  const cosa = String(c.cosa ?? "");
  if (!PERMESSI[app].includes(cosa)) return risposta({ errore: "richiesta" }, 400);

  // un tetto al giorno per app: la spesa non può scappare
  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data: conto, error } = await db.rpc("regalo_conta", { quale: app });
  if (error) { console.error("conto", error.message); return risposta({ errore: "conto" }, 500); }
  if (Number(conto) > LIMITE) return risposta({ errore: "limite" }, 429);

  try {
    if (cosa === "chiedi") {
      const d = await modello(app, {
        max_tokens: 260, system: VOCE[app], thinking: { type: "disabled" },   // risposta svelta: è una voce, non un tema
        messages: [{ role: "user", content: `<contesto>\n${String(c.contesto ?? "").slice(0, 6000)}\n</contesto>\n\nDomanda: ${String(c.domanda ?? "").slice(0, 600)}` }],
      });
      const testo = (d.content ?? []).filter((x: { type: string }) => x.type === "text").map((x: { text: string }) => x.text).join(" ").replace(/[*_#`]/g, "").trim();
      return testo ? risposta({ testo }) : risposta({ errore: "vuoto" }, 502);
    }
    const k = COMPITI[cosa], immagine = String(c.immagine ?? "");
    if (!/^[A-Za-z0-9+/=]{200,}$/.test(immagine)) return risposta({ errore: "foto" }, 400);
    const d = await modello(app, {
      max_tokens: k.massimo, system: k.sistema,
      tools: [{ name: "esito", description: "Consegna il risultato", input_schema: k.schema }], tool_choice: { type: "tool", name: "esito" },
      messages: [{ role: "user", content: [{ type: "image", source: { type: "base64", media_type: "image/jpeg", data: immagine } }, { type: "text", text: "Ecco la foto." }] }],
    });
    const u = (d.content ?? []).find((x: { type: string }) => x.type === "tool_use");
    return u ? risposta(u.input) : risposta({ errore: "vuoto" }, 502);
  } catch (e) {
    console.error(cosa, String(e));
    return risposta({ errore: "servizio" }, 502);
  }
});
