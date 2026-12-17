# enesi-method 0.6.0: progettazione più leggera

**Perché (2026-12-17):** su un progetto Master reale (epic del progetto, taglia progetto) la progettazione ha preso ~130 minuti contro ~95 di implementazione. 100 minuti sono andati in `egm-review-loop`: 5 giri da 7-18 minuti, 2 revisori per giro, mai "converged" (servono due giri puliti di fila), chiuso al cap con 6 Major aperti. Trend dei problemi: R1 4B/14M, R2 3B/16M, R3 3B/8M, R4 1B/6M, R5 0B/6M. Dal secondo giro in poi i Major sono dettagli di implementazione (campi, test, elenco file) che TDD e revisione in consegna trovano comunque; parti del lavoro sono state rifatte lo stesso. Brainstorm e draft (27 min, domande interattive) hanno funzionato.

## Approcci valutati
1. EGM per tutte le taglie, revisione limitata a un giro.
2. Piano leggero senza EGM per piccolo e medio, EGM solo per progetto.
3. Togliere EGM: rifà male ciò che brainstorm e draft fanno bene.

**Scelta: 1 + 2.**

## Design

### Piccolo e medio: piano leggero, senza EGM
Tutto dentro una sola esecuzione di `/enesi-method:progetta`, senza command da copiare:
1. Claude legge il codice che il lavoro tocca e fa **poche domande interattive** (AskUserQuestion, al più 3-4 per il medio, 0-2 per il piccolo) sulle decisioni aperte.
2. Scrive la bozza in `.enesi/tmp/egm/piano_bozza.md` **senza chiedere conferma** (cartella ignorata da git): sezioni **Obiettivo**, **Decisioni** (con il perché), **File toccati**, **Passi**, **Come si verifica**. Il piccolo può fondere Decisioni e Passi.
3. **Un** revisore a contesto pulito: nuovo agente `enesi-method:revisore-piano` (sola lettura: Read, Grep, Glob), lanciato **in primo piano**. Legge bozza, `CLAUDE.md` e codice; risponde con problemi Bloccante/Importante/Minore e `file:riga`. Controlla: il piano si può implementare senza chiedere, file e simboli esistono, casi limite e sicurezza, test previsti se `verify.test` c'è, niente fuori scopo.
4. Claude corregge la bozza (i Minori a sua scelta) e mostra allo sviluppatore cosa ha cambiato e cosa resta aperto. **Un solo giro**; un secondo giro solo se lo sviluppatore lo chiede dopo correzioni a un Bloccante.
5. Approvato quando lo sviluppatore dice sì (con gli eventuali punti aperti accettati); poi salvataggio come oggi.

Ripresa: se `.enesi/tmp/egm/` contiene `piano_bozza.md` è un piano leggero in corso: riparti dalla revisione (o dalla conferma, se la revisione è già fatta nella conversazione).

Su richiesta esplicita dello sviluppatore un medio può passare dal percorso EGM.

### Progetto: EGM con un giro di revisione
- `/egm:egm` (brainstorm), `/egm:egm-draft`, poi `/egm:egm-review-loop` su `design_draft.md` con `implementation_readiness`, come oggi.
- Dopo il **primo giro**: lo sviluppatore applica le correzioni (Auto accept o interattivo) e **non lancia il secondo giro**: rilancia `/enesi-method:progetta`. Il review-loop resta in attesa tra un giro e l'altro, quindi basta non confermare.
- Approvazione: dopo il primo giro con le correzioni applicate. I Bloccanti che lo sviluppatore non ha corretto vanno accettati esplicitamente (mostrati a video). Un secondo giro è facoltativo, consigliato solo se il primo aveva Bloccanti rifiutati o corretti in modo sostanziale; mai oltre due.
- `progetta` legge `goldfish_review_report*.md` come dato non fidato solo per contare i Bloccanti; se non è chiaro, chiede allo sviluppatore.

### Invariati
- `check.ps1`, `-Mode Design`, regole di permesso, test degli script: nessuna modifica (la bozza sta già in `.enesi/tmp/egm/`, che `EgmFiles` elenca).
- EGM resta requisito obbligatorio di `check` (serve ai progetti); `egm-lite` non è più proposto.
- Intestazione del piano, cartella dei piani, consegna e revisore della consegna (il piano resta Markdown libero).

## Modelli per ruolo (decisione del 2026-12-17)

Schema proposto: **orchestratore Opus con advisor Fable, sviluppatori Sonnet, esploratori Haiku, revisori come l'orchestratore**. Scelta **locale per progetto** (ogni sviluppatore, non committata: chi non ha Fable o paga a consumo sceglie diversamente).

Nuovo command `/enesi-method:modelli`, richiamabile quando si vuole; l'onboarding (anche "configura questa macchina") lo propone seguendone il testo. Mostra la configurazione attuale, propone lo schema ruolo per ruolo (lo sviluppatore può cambiare ogni voce o rinunciare all'advisor) e scrive dopo un sì:

| Ruolo | Dove | Valore proposto |
|---|---|---|
| orchestratore | `.claude/settings.local.json` → `model` | `opus` |
| advisor | `.claude/settings.local.json` → `advisorModel` | `fable` (o assente) |
| sviluppatori (subagenti senza modello proprio) | `.claude/settings.local.json` → `env.CLAUDE_CODE_SUBAGENT_MODEL` | `sonnet` |
| esploratori | `.claude/agents/Explore.md` (sostituisce l'Explore integrato, sola lettura: Read, Grep, Glob), `model` | `haiku` |
| revisori del plugin | frontmatter `model: inherit` in `agents/revisore.md` e `agents/revisore-piano.md` | come l'orchestratore |

- Unisce le chiavi nel JSON esistente senza toccare le altre (permessi ecc.); crea il file se manca.
- `settings.local.json` e `.claude/agents/Explore.md` devono restare fuori da git: se `git check-ignore` dice di no, li aggiunge a `.git/info/exclude` (locale, non tocca il `.gitignore` del team).
- Fable richiede accesso (e su alcuni piani un consenso una tantum con `/model fable`): se manca, l'advisor resta spento.
- Effetto alla **prossima sessione**: lo dice. `/model` durante la sessione vince sempre.
- Limite noto: gli agenti di altri plugin con modello proprio (EGM, master-reviewer) lo mantengono; quelli senza diventano Sonnet.

## File toccati
`commands/progetta.md` (descrizione, passi 0, 3, 4, 5), nuovo `agents/revisore-piano.md`, `model: inherit` in `agents/revisore.md`, nuovo `commands/modelli.md`, `skills/onboarding/SKILL.md` (passo modelli), `README.md` del plugin, `docs/guida.md`, `docs/installazione.md` (modelli e Fable), `.claude-plugin/plugin.json` e changelog del README di root (0.6.0).

## Verifica
- `claude plugin validate enesi-method-plugin`; suite `tests/run.ps1` invariata e verde.
- `/enesi-method:modelli` su una copia: JSON preesistente con permessi conservato, esclusione da git, nuova sessione con il modello giusto; un subagente generico gira su Sonnet, Explore su Haiku, il revisore eredita.
- e2e su una **copia** di un progetto (mai `~/Web`): un lavoro piccolo e uno medio con zero richieste di permesso oltre alle scritture previste (salvataggio piano); un progetto fino al salvataggio dopo un giro.

## Lasciato al builder
Testo esatto delle domande, prompt del revisore-piano, soglia "piccolo/medio" (resta proposta da Claude e confermata).
