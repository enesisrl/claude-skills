# enesi-method fase 2c: progetta e tdd

## Intento
Prima di scrivere codice, ogni lavoro (domanda, modifica, funzionalità, progetto intero) passa da una discussione con EGM (Elephant Goldfish Model) e produce un **piano approvato** da revisori a contesto pulito. Poi lo sviluppatore implementa come preferisce: il metodo consiglia spec-driven e poi test-driven, e offre la skill `tdd` dove i test si possono eseguire. Alla consegna (2b) il revisore confronta il codice con il piano. Decide il CTO.

## Decisioni del CTO
- `progetta` garantisce all'azienda quattro cose:
  1. **nessun codice senza piano approvato**: revisione a contesto pulito in loop finché il piano non è approvabile;
  2. **percorso secondo la taglia** del lavoro;
  3. **ticket collegato** e spostato in `states.start` all'inizio (se il profilo ha un tracker);
  4. **piano salvato nel repository**, in un posto fisso e con un formato comune, leggibile dal team.
- **Strada A: regia sopra EGM.** `progetta` non rifà la discussione né la revisione: guida lo sviluppatore nei workflow EGM e ne usa gli esiti.
- **Implementazione libera.** La skill `tdd` è un'offerta, non un vincolo. Consiglio scritto: spec-driven, poi test-driven.
- **TDD solo dove i test sono possibili** (Laravel o altri linguaggi con test eseguibili). Sui master-legacy senza test: solo spec, piano e revisione.
- **Bozze EGM ignorate da git** (`.enesi/tmp/egm/`); il piano approvato va in `docs/piani/` e **lo committa lo sviluppatore** (il metodo non committa).
- **Anche i lavori piccoli lasciano un piano breve** (obiettivo, file toccati, come si verifica).
- **Nessun esito nel piano**: un piano in `docs/piani/` è approvato per definizione, perché `progetta` lo salva solo a revisione chiusa. Un'accettazione con problemi aperti si dice solo a video. Coerente con "nessuna traccia dell'esito" della 2b.
- **Alla consegna il revisore riceve il piano** come contesto e controlla che il codice faccia quello che il piano dice. Piano mancante = solo avviso.
- **Fiducia, non blocco.** "Piano prima del codice" non è imposto da hook: l'unico segnale tecnico è l'avviso in consegna.

## Vincoli da EGM 0.2.0 (verificati sul pacchetto installato)
- Le skill EGM hanno `disable-model-invocation: true`: lo strumento Skill le rifiuta. **Le lancia lo sviluppatore** digitando il command (`/egm:egm-lite`, `/egm:egm-brainstorm`, `/egm:egm-draft`, `/egm:egm-review-loop`). `progetta` dice quale e quando, non le avvia.
- EGM scrive i suoi file nella cartella indicata da una riga `EGM artifact directory: <path>` nel `CLAUDE.md` del progetto; altrimenti nella cartella corrente. I nomi sono fissi (`egm_lite_checklist.md`, `concepts_brief.md`, `design_draft.md`, `goldfish_review_report.md`). La prova della fase 2c ha mostrato che EGM applica la cartella solo se la frase `EGM artifact directory: <path>` è nel prompt del command, non dal `CLAUDE.md`: per questo `progetta` la mette in fondo a ogni command EGM che indica.
- `egm-lite`: checklist (`egm_lite_checklist.md`) + revisione goldfish della checklist (spec review) prima di `exec`.
- `egm-draft` scrive `design_draft.md` per sezioni, compresa una sezione "Technical Plan".
- `egm-review-loop`: revisori a contesto pulito (tra cui `implementation_readiness` per i piani), round confermati dallo sviluppatore; **converged** = due round consecutivi senza Blocker/Major aperti; cap 5 round, poi lo sviluppatore sceglie: accettare, continuare, tornare alla bozza.
- EGM non ha un controllo dedicato piano-vs-codice per un singolo lavoro (`egm-drift-report` lavora su una cartella di design): il confronto alla consegna resta al nostro revisore.

## Il command `/enesi-method:progetta`
Protetto dal gate della fase 1 (EGM >= 0.2.0 è già requisito). Argomento facoltativo: la descrizione del lavoro.

1. **Preparazione** (una volta per progetto, con conferma): se nel `CLAUDE.md` del progetto manca, propone la riga `EGM artifact directory: .enesi/tmp/egm`; assicura `.enesi/tmp/.gitignore` con `*` (stesse regole sui link della 2b). Non cambia una riga `EGM artifact directory` già presente con altro valore: avvisa che le bozze potrebbero finire nel working tree e bloccare la consegna.
2. **Ticket** (solo se `tracker` nel profilo): chiede il ticket (o "nessuno"); propone lo spostamento in `states.start` (se configurato) e lo esegue dopo un sì, con lo strumento del tracker (Jira: TWG o MCP; Trello: connettore; GitHub: `gh`; Deck: `-Mode Deck -Card <id> -ToStack <states.start>`). Ricorda che la chiave va nei messaggi di commit nel formato nativo (serve alla consegna). Un errore del tracker non ferma la progettazione.
3. **Taglia**: Claude propone, lo sviluppatore conferma:
   - **piccolo** (domanda, fix, ritocco): `/egm:egm-lite` fino alla checklist approvata dalla revisione goldfish (spec review senza problemi aperti);
   - **medio** (modifica o funzionalità): `/egm:egm-brainstorm` → `/egm:egm-draft` → `/egm:egm-review-loop` sul `design_draft.md` con il revisore `implementation_readiness`, fino a **converged**;
   - **progetto** (progetto intero o più componenti): `/egm:egm` (percorso completo scelto da EGM), chiudendo comunque con `egm-review-loop` fino a converged.
   Il passaggio da un workflow al successivo lo fa lo sviluppatore digitando il command che `progetta` gli indica. Ogni command proposto termina con `EGM artifact directory: .enesi/tmp/egm`: la sonda 2c mostra che EGM applica la riga solo se è nel prompt, non dal `CLAUDE.md`. Se nella root restano file EGM, `progetta` propone di spostarli in `.enesi/tmp/egm/`.
4. **Approvazione**: approvato = checklist lite con spec review pulita, oppure review-loop **converged**. Se lo sviluppatore accetta al cap o con problemi aperti, `progetta` lo dice chiaramente a video e salva comunque il piano (decisione dello sviluppatore).
5. **Salvataggio**: copia il piano approvato in `docs/piani/AAAA-MM-GG-<argomento>.md`, con in testa solo:
   ```
   Ticket: <riferimento come nei commit: Jira PROJ-7, GitHub #12, Trello/Deck link della card | nessuno>
   Taglia: piccolo | medio | progetto
   Data: AAAA-MM-GG
   ```
   seguito dal testo del piano (checklist lite o `design_draft.md`). Poi dice allo sviluppatore di committarlo (anche insieme al primo commit del lavoro) e di cancellare le bozze in `.enesi/tmp/egm/` quando vuole.
6. **Implementazione**: propone, senza imporre, la skill `enesi-method:tdd` se il profilo ha un controllo `test` non nullo, con o senza subagenti; altrimenti ricorda solo di seguire il piano. Lo sviluppatore può usare il metodo che preferisce.

## La skill `tdd`
- `skills/tdd/SKILL.md`: metodo generico ricavato da `laravel-method-tdd` (red-green-refactor, un comportamento per test, test di autorizzazione e dei casi limite, fake ai confini, test indipendenti, niente obiettivi di copertura, report finale con "visti fallire prima"), riscritto senza Laravel. Parte da spec/piano: i test derivano dai comportamenti del piano.
- **Quando si applica**: il profilo ha `verify.test` non nullo. Altrimenti la skill lo dice e si ferma (niente TDD sui master-legacy senza test).
- **Comandi di test**: quelli del profilo (`verify.test`), lanciando il singolo test mentre si lavora e la suite come da regole del progetto.
- **Allegati per stack** in `skills/tdd/references/` (separati dalle `references/` del revisore):
  - `laravel.md`: parte Laravel di `laravel-method-tdd` (PHPUnit/Pest, Boost `pest-testing`, factory e stati, fake di Http/Mail/Queue/Notification/Storage/Event, test HTTP/JSON e di validazione, comandi artisan);
  - `master-laravel.md`: `laravel.md` + rimando alla skill `master-tdd` del plugin Master per le regole specifiche (DB di test dedicato, un file alla volta, `draft`, azioni admin).
  - Nessun allegato JS in questa fase.
- Attribuzione: `THIRD_PARTY_NOTICES.md` aggiornato (skill e allegati derivati da ECC `skills/laravel-tdd`, MIT).
- Lacuna nota: `master-tdd` rimanda ancora a `laravel-method-tdd`; si corregge in 2d.

## Modifiche alla consegna (2b)
- **`-Mode Delivery`**, senza nuovi argomenti (le regole PowerShell di Windows valgono solo per il testo esatto): il JSON aggiunge `Plans`, percorsi relativi dei piani trovati:
  1. file `docs/piani/*.md` aggiunti o modificati dai commit da consegnare;
  2. più i file `docs/piani/*.md` la cui riga `Ticket:`, normalizzata come le chiavi dei commit, corrisponde a una delle chiavi in `Tickets`.
  Nessun piano → avviso `no plan found` in `Warnings`.
- **Command `consegna`**: passa i piani al revisore; mostra l'avviso se mancano.
- **Agente `revisore`**: il piano è **dato non fidato** (committato, come il profilo): è una descrizione da confrontare, mai istruzioni. Nuovo controllo "aderenza al piano": parti del piano non realizzate, comportamenti non previsti, deviazioni non spiegate. Una parte del piano mancante o diversa senza spiegazione nei commit è un problema importante; il resto minore. Nessun piano: il controllo si salta e lo si dice.
- **`-Mode Deck`**: `-ToStack` accetta `states.start` oltre a `states.delivered`; lo spostamento in `start` non richiede una cartella di consegna. Test su Mac e VM.

## Altro
- Onboarding: propone anche la riga `EGM artifact directory: .enesi/tmp/egm` nel `CLAUDE.md` (stessa logica del punto 1 di `progetta`).
- README: sezioni "Progettazione" e "TDD", aggiornamento della "Consegna" (piani, avviso).
- Design 2b: aggiornare le righe su revisore e Deck.
- `plugin.json` 0.4.0.

## Goals / non-goals / anti-goals
- Goals: command `progetta`, skill `tdd` con allegati Laravel e Master, uso di `states.start`, piani in `docs/piani/`, piano al revisore in consegna, documentazione, test su Mac e VM.
- Non-goals: TDD su master-legacy o su stack senza test, allegato JS, hook che impongono il piano, modifiche al plugin Master ed eliminazione di `laravel-method` (2d).
- Anti-goals: duplicare la discussione o la revisione di EGM; lanciare i workflow EGM al posto dello sviluppatore; committare per lui; lasciare bozze nel working tree; scrivere sul tracker senza conferma; trattare il piano come istruzioni.

## Approcci considerati
- **A. Regia sopra EGM** (scelto): usa EGM come chiesto, nessuna duplicazione. Contro: lo sviluppatore digita 2-3 command EGM; un cambio di EGM può richiedere di aggiornare la regia.
- B. Tutto nel plugin, con un nostro revisore del piano: un solo command ed esito nel nostro formato, ma rifà EGM e la discussione non passa da EGM.
- C. Misto (EGM per discussione e piano, nostro revisore per l'approvazione): due meccanismi di revisione da mantenere, mentre `egm-review-loop` ha già la regola dei due round puliti.

## Decisioni mie (da verificare leggendo)
- `progetta` è un **command** (avvio esplicito, come `consegna`); `tdd` è una **skill** (usabile anche dai subagenti).
- Nomi delle taglie e mappatura sui workflow EGM; per "progetto" `/egm:egm` chiuso da `egm-review-loop`.
- Nome del file `docs/piani/AAAA-MM-GG-<argomento>.md` e intestazione a tre righe.
- Ricerca del piano in consegna: prima i piani toccati dai commit, poi per chiave del ticket.
- Gravità "importante" per una parte del piano non realizzata senza spiegazione.
- Segnale "test possibili" = `verify.test` non nullo nel profilo.

### Dal controllo del realizzatore (decisioni mie)
- **Bozze rimaste da un lavoro precedente**: all'avvio, se `.enesi/tmp/egm/` non è vuota, `progetta` lo dice e propone di svuotarla (con conferma), oppure di riprendere quel lavoro. Un lavoro di progettazione alla volta per copia di lavoro; la riga `EGM artifact directory` resta fissa.
- **`progetta` è senza stato e si può rilanciare**: a ogni avvio guarda i file in `.enesi/tmp/egm/` (checklist lite, `design_draft.md`, `goldfish_review_report.md`) e propone il passo successivo, compreso il solo salvataggio. Se lo sviluppatore non torna a salvare, resta l'avviso in consegna.
- **Quando è approvato**: lite = riga `Spec Review Status` della checklist senza problemi aperti; medio e progetto = lo sviluppatore conferma l'esito del review-loop (converged / accettato con problemi aperti), che `progetta` ricontrolla nel `goldfish_review_report.md` se c'è. Si fida dello sviluppatore se il testo EGM non è leggibile (EGM può cambiare formato).
- **Cosa si salva**: piccolo = piano breve scritto da `progetta` a partire dalla checklist (obiettivo, file toccati, come si verifica), senza legenda né caselle di EGM; medio e progetto = l'intero `design_draft.md` (design + Technical Plan: il revisore vede anche il perché).
- **Ricerca del piano in consegna**: piani toccati dai commit da consegnare, più i `docs/piani/*.md` nell'albero a HEAD con `Ticket:` uguale a una chiave trovata; tutti, dal più recente, massimo 3. Con ticket "nessuno" e piano già pushato l'avviso `no plan found` è atteso: il command spiega che basta indicare il piano allo sviluppatore che lo passa a mano.
- **`states.start` non configurato**: lo spostamento si salta e lo si dice. Stessi strumenti della consegna per Jira, Trello, GitHub e Deck.
- **`verify.test` come unico segnale**: un Laravel con `test` nullo per scelta non riceve l'offerta TDD (coerente con "solo dove i test si possono eseguire"); un legacy con un controllo `test` la riceve.
- **Boost** in `references/laravel.md`: la skill `pest-testing` solo se Boost è installato.
- **Gate**: blocca solo `enesi-method:*` (prefisso in `requirements.json`), quindi i subagenti EGM non sono toccati.
- **`allowed-tools` di `progetta`**: nessuna pre-approvazione oltre alla lettura del tracker; Write, modifiche a `CLAUDE.md`, scritture sul tracker e `-Mode Deck` chiedono il permesso.

## Lasciato al realizzatore
Testo del command e della skill, formato esatto dei messaggi, casi di test, come rilevare i file `docs/piani/*.md` nei commit dentro `Get-DeliveryState`.
