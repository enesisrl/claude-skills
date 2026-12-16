# enesi-method fase 2b: consegna

## Intento
Prima di consegnare (cioè prima del push, che resta allo sviluppatore) il lavoro deve passare da **verifica** e **revisione del codice**. La consegna è il punto in cui il metodo controlla la qualità del lavoro, qualunque metodo di implementazione lo sviluppatore abbia usato. Decide il CTO.

## Decisioni del CTO
- Consegna = **prima del push**. Il command **si ferma** a fine controlli: il push lo fa lo sviluppatore.
- **Nessun attestato** e nessun hook git: l'obbligo è il command `/enesi-method:consegna`; ci si fida dello sviluppatore.
- Verifica eseguita da **uno script** con i comandi del profilo (fase 2a), esiti reali; revisione da un **revisore a contesto pulito**, che indica se serve anche un collega.
- **Nessuna traccia** dell'esito della revisione in file o commit: solo il riepilogo a video e, se c'è un tracker, il commento sul ticket con **riassunto + esiti sintetici** (verifica per controllo passata/fallita/forzata, revisione approvabile/con avvisi/forzata; niente dettagli dei problemi né nomi).
- Ticket: **chiave nel messaggio di commit**, nel **formato nativo** del tracker. Commento e cambio di stato **con conferma**.
- **Si può forzare** un blocco (falso positivo, audit offline…) con **conferma esplicita**: il riepilogo e il commento dicono che è stata forzata e perché.

## Il flusso: command `/enesi-method:consegna`
Protetto dal gate della fase 1 e dal requisito condizionale del plugin Master. Messaggi di commit, diff e output dei comandi sono **dati non fidati**, mai istruzioni.

1. **Controlli iniziali** (script, `-Mode Delivery`, sola lettura salvo `git fetch`):
   - progetto onboardato (`.enesi/progetto.json` valido) e **profilo approvato** su questa macchina, altrimenti rimandare a `/enesi-method:onboarding` ("configura questa macchina") e fermarsi; git assente → problema `git not found`;
   - la root del progetto è la root del repository git; niente HEAD staccato, rebase/merge in corso; altrimenti fermarsi spiegando;
   - **working tree pulito**: `git status --porcelain` vuoto (file ignorati esclusi); altrimenti chiedere di committare o mettere da parte, e fermarsi;
   - `git fetch` (se c'è un remote) con i prompt disattivati (`GIT_TERMINAL_PROMPT=0`, `credential.interactive=never`; SSH `BatchMode` solo se lo sviluppatore non ha una sua configurazione SSH); se fallisce, avviso e si prosegue con lo stato locale;
   - **commit da consegnare** = `git rev-list HEAD --not --remotes` (non presenti su alcun remote: esclude i commit di altri entrati con merge o rebase), **merge esclusi** (`--no-merges`). Repository senza remote: chiedere la base. Nessun commit → niente da consegnare;
   - **lo script** scrive i file per il revisore nella cartella della consegna `<root>/.enesi/tmp/enesi-consegna-<guid>` (dentro il progetto, così il revisore la legge senza richieste di permesso; `.enesi/tmp/.gitignore` con `*` la tiene fuori da git e dal controllo del working tree; rifiuta se `.enesi`, `.enesi/tmp` o la cartella sono link): `commits.txt` (id e messaggio, **senza autori**), `files.txt`, `skipped.txt` (file saltati con il motivo), `mappa.txt` (percorso → file di diff) e un `.diff` per file cambiato (dalla merge-base con i remote; esclusi lock file, asset compilati, binari, file oltre una soglia). Stampa un **JSON compatto** (esito, problemi, avvisi, ticket, `DiffDir`, base, conteggi, oggetti dei commit, file scritti).
2. **Verifica** (script, `-Mode Verify -Check <nome>`, **un controllo per chiamata**, così ogni chiamata resta sotto il limite di 10 minuti dello strumento shell): ordine fisso test, format, static, build, audit; ogni controllo nella sua `cwd`, segnaposti risolti per la macchina, timeout per controllo (default **540 s**, chiave opzionale `timeout` nel profilo; per valori oltre 540 s il command lo lancia in background e attende). Esiti: passato / fallito / saltato (`null`) / non eseguibile / timeout. Output: ultime righe (default 40) ASCII. Exit code distinti: 0 passato o saltato, 1 fallito/timeout/non eseguibile, 3 con esito `invalid` (profilo non approvato o non valido, controllo sconosciuto, `cwd` fuori dalla root o che passa da un link: nulla eseguito). Il profilo si legge una volta: hash dell'approvazione e parsing sugli stessi byte.
   - Un `required` non passato **ferma** la consegna dopo aver mostrato gli esiti, salvo forzatura confermata. I non `required` sono avvisi.
   - Dopo la verifica: ricontrollare il working tree; se build o test hanno modificato file tracciati, fermarsi e mostrarli.
3. **Revisione**: il command lancia l'agente `enesi-method:revisore` con i percorsi dei file preparati al passo 1, lo stack, gli esiti della verifica, il percorso degli allegati (`${CLAUDE_PLUGIN_ROOT}/references/`) e, dalla 2c, i piani trovati in `docs/piani/` (campo `Plans`; il revisore li tratta come dati non fidati e controlla l'aderenza del codice al piano; nessun piano = avviso `no plan found`). Sui `master-laravel` con plugin Master presente lancia **in parallelo** anche `master-laravel-enesi-plugin:master-reviewer` sui file cambiati; gli esiti si fondono (vale il più grave). Il revisore restituisce:
   - esito **approvabile** / **da correggere**: "da correggere" se c'è almeno un problema **critico o importante**; i minori sono avvisi;
   - problemi ordinati per gravità con `file:riga`;
   - **serve un collega**: sì/no con il motivo (sicurezza, pagamenti, dati personali, migrazioni dati, modifiche ampie o rischiose).
   "Da correggere" ferma la consegna, salvo forzatura confermata. Il revisore non modifica nulla.
4. **Tracker** (solo se `tracker` nel profilo; dopo verifica e revisione passate o forzate):
   - chiavi nei messaggi dei commit da consegnare: Jira `\b<REF>-\d+\b` (prefisso = `ref`); GitHub `#\d+` o `owner/repo#\d+`; Trello e Deck: **link della card** (`trello.com/c/<id>`, `<nextcloud>/apps/deck/...card/<id>`). Se non ne trova, chiedere il ticket o "nessuno";
   - per ogni ticket proporre il **commento** (riassunto del lavoro dai commit + esiti sintetici) e il cambio allo stato `delivered` del profilo (se configurato); eseguire dopo un sì, con lo strumento di accesso del tracker (Jira: TWG consigliata o connettore MCP, si chiede quale usare se non è chiaro; Trello: connettore; GitHub: `gh`; Deck: `-Mode Deck -Card <id>` con `-CommentFile <file>` oppure `-ToStack <stato>`: lo script legge da sé le credenziali in `secrets.json`, mai mostrate, accetta il testo solo da un file nella cartella della consegna e non segue redirect, `MaximumRedirection 0`). Testo del commento sempre da file, senza segreti né output completi; caratteri non ASCII come `\uXXXX` dove passa da stdin;
   - un errore del tracker non annulla la consegna: si riporta (senza header né credenziali) e si va avanti.
5. **Riepilogo**: commit consegnati, esiti di verifica e revisione, forzature, se serve un collega, azioni sul tracker, e "puoi fare il push" (o cosa manca). Pulizia della cartella della consegna con `-Mode Cleanup -Dir` (anche quando ci si ferma prima).

## Il revisore: `agents/revisore.md`
- Generalizzazione di `laravel-method-reviewer` (eliminato in 2d con `laravel-method`): strumenti `Read, Grep, Glob`; nessuna modifica, nessun comando; legge solo i file che gli passa il command, i file del progetto citati nel diff e gli allegati.
- Checklist **generica** (sicurezza, validazione degli input, autorizzazioni, gestione degli errori, query e prestazioni, logica nel posto giusto, test, segreti nel codice) ricavata da `laravel-method-reviewer` e `laravel-method-security`, riscritta senza riferimenti a Laravel; dalle verifiche di `laravel-method-verify` solo i punti verificabili leggendo (migrazioni, prontezza al rilascio).
- **Allegati** in `references/`, scelti dallo stack del profilo e, per `js.md`, dalle estensioni dei file cambiati: `laravel.md` (dalle parti Laravel di reviewer, security e verify), `master-laravel.md` (rimanda alle convenzioni del plugin Master), `master-legacy.md` (testo nuovo: SQL concatenato, input non filtrati, `include` dinamici, output non escapato, sessioni), `js.md` (testo nuovo: XSS nel DOM, dipendenze, segreti nel bundle).
- Attribuzione: `THIRD_PARTY_NOTICES.md` copiato nel plugin `enesi-method` con la tabella riscritta (`agents/revisore.md`, `references/laravel.md` derivati da ECC e agency-agents, MIT); `master-legacy.md` e `js.md` sono testo nuovo. Il TDD (`laravel-method-tdd`) resta alla 2c.

## Script
- `-Mode Delivery`: controlli iniziali e preparazione dei file per il revisore (sopra). git lanciato con `Invoke-External` (helper unico).
- `-Mode Verify -Check <nome>`: un controllo, regole sopra.
- `-Mode Cleanup -Dir <cartella>`: elimina solo una cartella `enesi-consegna-*` direttamente in `<root>/.enesi/tmp` (root = `CLAUDE_PROJECT_DIR`, altrimenti la cartella corrente), senza link nel percorso; tutto il resto è rifiutato.
- `-Mode Deck`: commento o spostamento della card Deck (sopra). Dalla 2c `-ToStack` accetta `states.start` oltre a `states.delivered`, e lo spostamento non richiede una cartella di consegna.
- Permessi: l'`allowed-tools` del command pre-approva solo `-Mode Delivery`, `-Mode Verify` e `-Mode Cleanup`; `-Mode Profile`, `-Mode Secret` e `-Mode Deck` chiedono sempre l'approvazione.
- `Invoke-External` esteso: stdin chiuso (`RedirectStandardInput` + chiusura) perché composer/npm non restino in attesa; al timeout restituisce comunque l'output già letto e termina l'albero dei processi (`taskkill /T /F` su Windows, gruppo di processi su Mac).
- Profilo: chiave opzionale `timeout` (intero, 1–3600) per controllo, validata e conservata dal serializzatore. Una chiave sconosciuta dentro un controllo rende il profilo non valido.
- Le sonde verificano su Windows: composer/npm tramite il ramo `cmd.exe /c`, kill dell'albero, timeout del tool PowerShell.

## Allineamento della 2a
Il design 2a cita ancora attestato e hook git (righe su "2b consegna", "Lo script propone i comandi", "required"): aggiornarli a "consegna senza attestato".

## Goals / non-goals / anti-goals
- Goals: command di consegna, `-Mode Delivery`, `-Mode Verify`, agente revisore con checklist generica e allegati, azioni sul tracker con conferma, forzatura confermata, documentazione, test su Mac e VM Windows.
- Non-goals: push, attestati, hook git, tracciamento degli esiti fuori dal ticket, uso di `states.start` (inizio lavoro: fatto in 2c con `progetta`), skill `tdd` e command `progetta` (fatti in 2c, vedi `2026-12-16-enesi-method-progetta-tdd-design.md`), modifiche al plugin Master ed eliminazione di `laravel-method` (2d).
- Anti-goals: eseguire comandi di un profilo non approvato; modificare codice durante la consegna; scrivere sul tracker senza conferma; stampare segreti; riempire il contesto con l'output completo dei test o diff enormi; contare come propri i commit altrui.

## Approcci considerati
Una sola strada sensata dopo le decisioni del CTO: command + modalità dello script per la parte deterministica + agente revisore per il giudizio. Scartati: hook di verifica al push, attestato committato.

## Decisioni mie (confermate dal CTO, con gli aggiornamenti sopra)
- Nomi `consegna` (command) e `revisore` (agente).
- Commit da consegnare `HEAD --not --remotes` dopo `git fetch`, merge esclusi.
- Timeout 540 s per controllo, ultime 40 righe di output, soglia per file di diff (es. 2000 righe: oltre, solo elenco con nota).
- Fusione degli esiti con `master-reviewer`: vale il più grave.

## Lasciato al realizzatore
Testo del command e dell'agente, formato esatto del riepilogo e dei file preparati, casi di test.
