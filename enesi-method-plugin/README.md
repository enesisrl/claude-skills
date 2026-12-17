# enesi-method — Claude Code Plugin

Metodo di lavoro Enesi, versione 0.7.0. I comandi, nell'ordine in cui si usano:

1. **`/enesi-method:check`**, una volta per macchina: uno script PowerShell controlla i requisiti e Claude Code, non il modello, blocca le skill, i command e i subagenti `enesi-method:*` finché la macchina non è a norma;
2. **`/enesi-method:onboarding`**, una volta per progetto: rileva il tipo di sito, prepara il contesto per Claude e registra il profilo con i comandi di verifica;
3. **`/enesi-method:modelli`**, facoltativo (lo propone l'onboarding): modelli per ruolo (orchestratore, advisor, sviluppatori, esploratori) impostati in locale;
4. **`/enesi-method:progetta`**, per ogni lavoro: piano approvato prima del codice (leggero per piccolo e medio, EGM per i progetti);
5. implementazione libera, con la skill **`enesi-method:tdd`** proposta quando il profilo ha un comando di test;
6. **`/enesi-method:consegna`**, prima del push: verifica, revisione col piano e ticket.

**Documentazione**: [installazione su Mac e Windows](docs/installazione.md) · [guida al metodo](docs/guida.md). Questo README è il riferimento tecnico.

## Requisiti obbligatori

| Requisito | Come si controlla |
|---|---|
| **EGM** (`egm@egm`, google/elephant-goldfish-model), versione >= 0.2.0 | `claude plugin list --json`: abilitato, tutte le copie >= versione minima |
| **claude-code-setup** (`claude-code-setup@claude-plugins-official`), >= 1.0.0 | come sopra |
| **Graphify**: CLI `graphify` nel PATH (pacchetto PyPI `graphifyy`) e skill in `~/.claude/skills/graphify/SKILL.md` | `graphify --version` e presenza della skill. Un disallineamento di versione tra CLI e skill è solo un avviso (`uv tool upgrade graphifyy`) |

Le soglie e i comandi di installazione sono in `requirements.json`.

## Requisiti condizionali e avvisi

- **Plugin Master** (`master-laravel-enesi-plugin`): >= 1.5.1, solo nei progetti Master Laravel.
- **`laravel-method` obsoleto**: è stato rimosso dal marketplace; se è ancora installato `-Mode Check`, `Hook` e `Gate` mostrano un avviso non bloccante con il comando `claude plugin uninstall laravel-method@enesi-claude-skills --scope <scope>`.

## Prerequisiti della macchina

- **Windows**: **Git for Windows** (di fatto necessario: senza `git` il comando `claude plugin marketplace add` fallisce, quindi nessun plugin si installa da GitHub). PowerShell 5.1 è già presente. Se Claude Code è installato con l'installer nativo, `%USERPROFILE%\.local\bin` non viene aggiunto al PATH: lo script lo gestisce, ma per usare `claude` dal terminale va aggiunto.
- **Mac**: `pwsh` (`brew install powershell`).

## Installazione

Guida completa, con prerequisiti e problemi frequenti: [docs/installazione.md](docs/installazione.md).

```bash
claude plugin marketplace add https://github.com/enesisrl/claude-skills
claude plugin install enesi-method@enesi-claude-skills
```

## Uso

```
/enesi-method:check
```

Elenca ciò che manca con i comandi di installazione per il tuo OS (non li esegue: li lanci tu) e, in fondo, i plugin **consigliati** (Ponytail, RTK, Caveman, Superpowers, MarkItDown). I consigliati compaiono solo qui e non bloccano mai nulla.

**MarkItDown** converte PDF e documenti Office in Markdown prima che Claude li legga (meno token). Dopo l'installazione usa lo strumento MCP `convert_to_markdown` per leggere file PDF/Office. Gira in locale su STDIO: non usare la modalità HTTP, che non ha autenticazione e legge qualsiasi file accessibile all'utente. Il controllo cerca solo `markitdown-mcp`: la CLI e la registrazione con `claude mcp add` sono passi dello sviluppatore.

## Onboarding del progetto

```
/enesi-method:onboarding
```

Da lanciare una volta per progetto, sito esistente o nuovo (anche a voce: "fai l'onboarding del progetto", "nuovo progetto Master"). All'avvio Claude riceve un avviso, che non blocca nulla:

- in un repository git senza profilo: `This project is not onboarded: run /enesi-method:onboarding.`;
- con un profilo nuovo o cambiato e non ancora approvato su questa macchina (anche se illeggibile): `The project profile .enesi/progetto.json is new or changed and not approved on this machine: run /enesi-method:onboarding and choose 'configura questa macchina'.`

Cosa fa, chiedendo conferma prima di ogni installazione o modifica:

1. **Sito nuovo o esistente.** Su una cartella vuota chiede se è un Master Enesi e propone `master-install` (plugin Master) nella cartella della sessione; senza `.git` propone `git init`. Se il profilo c'è già propone tre strade (vedi "Clone di un progetto già onboardato").
2. **Rilevamento** con lo script (`-Mode Detect`, sola lettura, lanciato sempre dalla root del progetto): tipo (`master-laravel`, `laravel`, `master-legacy`, `other`), cartella dell'app, versione di Laravel, stato di Boost e comandi di verifica candidati. Lo sviluppatore conferma o corregge; propone `locale.json` se serve un PHP specifico.
3. **Plugin Master** (`master-laravel-enesi-plugin@enesi-master`, versione >= 1.5.1): requisito **solo nei progetti Master Laravel**. Se manca o è più vecchio mostra l'installazione (clone di `enesisrl/master-laravel-claude-plugin` + `install.ps1` / `install.sh`). La skill di onboarding è esente da questo requisito.
4. **`CLAUDE.md`**: se manca lo crea da un'analisi del sito; se c'è propone solo aggiunte, non lo riscrive. Propone anche la riga `EGM artifact directory: .enesi/tmp/egm` (bozze EGM fuori da git); una riga con un altro valore non la cambia, avvisa soltanto.
5. **Laravel Boost** (siti Laravel, PHP ^8.2, Laravel >= 12.41.1): se manca `vendor/` propone prima `composer install`; mostra gli agenti di `boost.json` (proposta: solo `claude_code`) e lo installa; sui Master lo configura per funzionare dalla **root** (`private/config/boost.php` con `guidelines_path`, `mcp_config_path` e `skills_path` = `'../.claude/skills'`, poi `.mcp.json` con `<php> private/artisan boost:mcp`). Controlla sempre la voce `laravel-boost` di `.mcp.json` e la crea o corregge se manca o è diversa. Se `.mcp.json` contiene percorsi della macchina propone di metterlo in `.gitignore`. Al primo uso Claude Code chiede di approvare il server MCP del progetto. Con Laravel troppo vecchio o senza `composer.lock` salta Boost (sui Master propone `master-upgrade`).
   - **Database**: sui Master `boost:install` e il server `laravel-boost` avviano `artisan`, che si collega al DB del progetto (`private/.env`). Con il DB spento (es. Postgres di Dunebox) falliscono (`SQLSTATE... Connection refused`, MCP `failed`/`CONNECTION_CLOSED`): prima di Boost l'onboarding chiede di avviare i servizi e non cambia mai `DB_CONNECTION`. Se `laravel-boost` è `failed`, avvia il DB e riconnetti con `/mcp`.
   - **Pulizia di `private/`** (Master, solo onboarding completo): quando Boost funziona dalla root propone, voce per voce, di togliere i vecchi file Boost rimasti in `private/`: `CLAUDE.md`/`AGENTS.md` solo se contengono soltanto il blocco `<laravel-boost-guidelines>` (altrimenti toglie solo il blocco e propone di portare il resto nel `CLAUDE.md` della root), la sola voce `laravel-boost` di `private/.mcp.json`, le skill duplicate in `private/.claude/skills/`, gli stessi blocchi negli altri file per agenti. Non tocca `boost.json`, `config/boost.php`, `.ai/`, le impostazioni, gli agenti e i command.
6. **Profilo** `.enesi/progetto.json`, scritto dallo script (`-Mode Profile`) dopo la conferma, con la cartella dei piani (`plans_dir`) adatta al sito; dove la root è la web root propone anche `.enesi/.htaccess` (vedi "Profilo di progetto").
7. **Strumento di tracciamento** (facoltativo): vedi sotto.
8. **Modelli per ruolo** (scelta locale, si può saltare): propone `/enesi-method:modelli` (vedi "Modelli per ruolo").
9. **Graphify** (requisito del metodo): se `graphify` è nel PATH, aggiunge `graphify-out/` a `.gitignore` e costruisce il grafo del codice con `graphify update .` (solo AST: niente modello né costi). Il grafo resta **locale**. `graphify claude install` scrive la sezione `## graphify` in `CLAUDE.md` (committata); i suoi hook di Claude Code, che contengono il percorso assoluto dell'eseguibile, vengono spostati in `.claude/settings.local.json` (non committato). `graphify hook install` installa i git hook locali che tengono il grafo aggiornato e l'onboarding toglie da `.gitattributes` la riga del merge driver, così il working tree resta pulito per la consegna. Documenti, immagini e paper richiedono `/graphify --update`, che usa il modello: l'onboarding lo cita e non lo lancia. Senza `graphify` nel PATH il passo si salta (lo segnala `/enesi-method:check`). Sui Master con la root come web root non caricare `graphify-out/` via FTP.
10. **Claude Code Setup**: lancia `/claude-code-setup:claude-automation-recommender`, mostra le proposte in un messaggio a parte, chiede quali applicare (scelta multipla, con "nessuna, le valuto dopo") e le applica una alla volta, con conferma. Gli hook in `.claude/settings.json` non contengono percorsi assoluti della macchina: quelli che li richiedono vanno in `.claude/settings.local.json`.
11. **Riepilogo**: cosa è stato fatto (Graphify fatto o saltato, proposte applicate e lasciate da parte), cosa resta (sui Master: `laravel-boost` richiede il DB acceso), file da committare (`.gitignore` e `CLAUDE.md` per Graphify, mai `graphify-out/`), comprese le rimozioni in `private/`.

### File creati

| File | Dove | Nel repository |
|---|---|---|
| `.enesi/progetto.json` | root del progetto | sì |
| `.enesi/.htaccess` ("nega tutto": `.enesi/` non va servita dal web; proposto sui Master con la root come web root) | root del progetto | sì |
| `CLAUDE.md`, `.claude/skills/` di Boost, `private/config/boost.php` | root / `private/` | sì |
| `.mcp.json` | root del progetto | no, se contiene percorsi della macchina |
| `approvati.json` | `~/.claude/enesi-method/` | no |
| `locale.json` (percorsi degli eseguibili) | `~/.claude/enesi-method/` | no |
| `secrets.json` (credenziali Deck, modalità 600 su Mac/Linux) | `~/.claude/enesi-method/` | no |
| `.enesi/tmp/` (file temporanei di `/enesi-method:consegna`, bozze EGM in `.enesi/tmp/egm/`) | root del progetto | no: contiene un suo `.gitignore` con `*` |
| `<plans_dir>/AAAA-MM-GG-<argomento>.md` (piani approvati di `/enesi-method:progetta`; default `docs/piani/`) | root del progetto | sì, li committa lo sviluppatore |

### Profilo di progetto

Chiavi ammesse: `schema`, `stack`, `root_app`, `plans_dir`, `verify` (obbligatoria), `tracker`, `onboarded_with`; lo script rifiuta le chiavi sconosciute (anche dentro `tracker` e `tracker.states`). Ogni controllo (`test`, `format`, `static`, `build`, `audit`) è un comando come array con la sua cartella di lavoro, oppure `null`:

```json
"test": { "cmd": ["{php}", "artisan", "test"], "cwd": "private", "required": true }
```

Ogni controllo accetta anche `timeout` (opzionale, secondi, intero 1-3600, default 540): allo scadere il comando e i suoi processi figli vengono terminati. Un comando che lascia un processo in background con l'output ancora aperto risulta in timeout.

`plans_dir` (facoltativa) è la cartella dei piani: percorso relativo alla root con `/`, senza `..`, `.` né percorsi assoluti; se manca vale `docs/piani`. Le maiuscole devono corrispondere alla cartella in git. Sui progetti dove la root del repository è la document root del sito i piani committati sarebbero serviti dal web, quindi l'onboarding propone `private/docs/piani` sui `master-laravel` con l'app in `private/` (e sui `master-legacy` con una cartella `private/`), `.enesi/piani` sui `master-legacy` senza `private/`, e in entrambi i casi `.enesi/.htaccess` con `Require all denied` (con nginx il `.htaccess` non ha effetto: la cartella va esclusa nella configurazione del server). `HtaccessOk` di `-Mode Design` è solo un indizio: controlla che il file ci sia e contenga la regola, non che il server la applichi. Sui Master con il layout classico (web root `public/`, `root_app` = `.`) e sugli altri tipi resta `docs/piani`. Il plugin Master dalla 1.5.1 salva in `plans_dir` anche i piani di `master-upgrade`.

I segnaposto `{php}`, `{composer}`, `{node}`, `{npm}` si risolvono sulla macchina di ciascuno, così lo stesso profilo funziona su Mac e Windows. Il profilo si scrive solo con lo script, che lo valida; nel JSON passato allo script i caratteri non ASCII vanno scritti come `\uXXXX`.

### `locale.json`

`~/.claude/enesi-method/locale.json` (Windows `%USERPROFILE%\.claude\enesi-method\locale.json`), mai nel repository: percorsi degli eseguibili, globali o per progetto. L'onboarding propone di compilarlo se `php` non è nel PATH o il progetto vuole un PHP specifico (es. Dunebox su Mac).

```json
{ "tools": { "php": "/Users/x/.dunebox/bin/php" },
  "projects": { "/Users/x/Web/passaporto-prodotto": { "php": "/path/php8.3" } } }
```

Risoluzione: progetto, poi globale, poi il nome nudo dal PATH.

### `secrets.json`

`~/.claude/enesi-method/secrets.json`, mai nel repository, in modalità 600 su Mac/Linux: `{ "projects": { "<root>": { "deck": { "user": "...", "app_password": "..." } } } }`. Lo scrive solo lo sviluppatore, nel suo terminale, con `check.ps1 -Mode Secret` lanciato dalla root del progetto (chiede utente e password per le app, che non viene mostrata né stampata; da script si può passare il JSON su stdin); Claude non lo legge, non lo modifica e non lancia mai quel comando. Una password incollata in chat è esposta: va rigenerata in Nextcloud. Un eventuale `deck` rimasto in `locale.json` viene spostato da `-Mode Secret`.

### Riconferma del profilo

Il profilo è committato, quindi chiunque faccia push potrebbe cambiarne i comandi. A fine onboarding lo script salva l'impronta SHA-256 del profilo in `~/.claude/enesi-method/approvati.json` (chiave = percorso della root); l'impronta ignora i caratteri CR, così un checkout con fine riga CRLF (git su Windows) non revoca l'approvazione, e un profilo con lo stesso contenuto non viene riscritto. All'avvio, se il profilo non è approvato su questa macchina, Claude riceve l'avviso. Prima di eseguire i comandi del profilo (consegna) l'impronta viene ricontrollata: se il profilo è cambiato non si esegue nulla finché lo sviluppatore non lo riconferma. Per riconfermare, rilanciare `/enesi-method:onboarding`.

**Clone di un progetto già onboardato.** Se il profilo c'è già, l'onboarding propone tre strade: *configura questa macchina e riconferma il profilo* (controlla PHP e `locale.json`, il plugin Master, `vendor/` con `composer install` se manca, il DB acceso sui Master, ricrea la voce `laravel-boost` di `.mcp.json` se manca o è diversa, perché sui Master è in `.gitignore`, verifica l'accesso al tracker il grafo Graphify e i suoi hook locali (per macchina) e riconferma il profilo committato **invariato**, così le modifiche del team restano), *rifai l'onboarding* (parte dal profilo esistente: i suoi comandi e il suo tracker sono i valori proposti) o *lascia stare*.

## Strumento di tracciamento

Facoltativo, chiesto durante l'onboarding (dopo il profilo). Supportati **Jira**, **Trello**, **GitHub Issues/Projects** e **Nextcloud Deck**. Prima di collegare si verifica l'accesso: Jira con la CLI **TWG** consigliata (risparmio di token; se manca, Claude mostra l'installazione ufficiale e il login, che lancia lo sviluppatore) oppure, a scelta dello sviluppatore, con il connettore MCP Atlassian, Trello con il connettore Trello di Claude, GitHub con `gh` (il remote `origin` suggerisce il repository), Deck con l'API REST ufficiale di Deck (consigliata: `<ref>/index.php/apps/deck/api/v1.0`, header `OCS-APIRequest: true`, utente e **password per le app** di Nextcloud) oppure, a scelta dello sviluppatore, il server MCP della community `nextcloud-mcp-server` (via `uvx`). Progetto e board si scelgono sempre da elenchi reali letti dallo strumento (progetti e board Jira, board Trello, Project GitHub, board Deck con le loro colonne), mai a caso. Se la verifica fallisce non si collega nulla. Il profilo salva la chiave opzionale `tracker` (`type` = `jira`, `trello`, `github` o `deck`; `ref`, per Deck l'URL base `https://` di Nextcloud; `board` opzionale; `url`; `states.start`, `states.delivered`; mai credenziali), condivisa col team; ogni sviluppatore usa le proprie credenziali, e sul clone la strada "configura questa macchina" ne verifica l'accesso. Le credenziali Deck stanno solo nel `secrets.json` dello sviluppatore (`projects["<root>"].deck = { user, app_password }`), salvate da lui con `-Mode Secret` nel suo terminale (stdin, mai stampate; su Mac/Linux file in modalità 600); Claude non lo legge mai. All'inizio del lavoro (`/enesi-method:progetta`) il ticket può passare allo stato `start`; alla consegna (`/enesi-method:consegna`) riceve il commento e il cambio di stato `delivered`. Entrambi con conferma.

## Modelli per ruolo

```
/enesi-method:modelli
```

Imposta **solo in locale**, per il progetto corrente, il modello di ogni ruolo. Valori: alias `opus`, `sonnet`, `haiku`, `fable` (o un ID completo). Una domanda per ruolo, con la proposta per prima:

| Ruolo | Dove si scrive | Proposta, poi alternative |
|---|---|---|
| Orchestratore (sessione principale) | `model` in `.claude/settings.local.json` | `opus`, `sonnet`, `fable` |
| Advisor | `advisorModel` in `.claude/settings.local.json` | `fable`, `opus`, nessuno |
| Sviluppatori (subagenti senza modello proprio) | `env.CLAUDE_CODE_SUBAGENT_MODEL` in `.claude/settings.local.json` | `sonnet`, `opus`, `haiku` |
| Esploratori | `model` di `.claude/agents/Explore.md` | `haiku`, `sonnet`, integrato (nessun file) |

- **Merge, non sovrascrittura**: delle impostazioni tocca solo le tre chiavi sopra e conserva permessi e ogni altra voce; se `settings.local.json` non è JSON valido non scrive e lo dice. Con "nessuno" per l'advisor toglie `advisorModel`.
- **Fable** richiede accesso e, su alcuni piani, un consenso una tantum con `/model fable`: senza accesso l'advisor resta spento, non è un errore.
- **Esclusione da git**: i due file sono locali; se non sono ignorati propone di aggiungerli al file `info/exclude` di git (`git rev-parse --git-path info/exclude`) (non tocca il `.gitignore` del team).
- Le impostazioni valgono dalla **prossima sessione**; `/model` durante la sessione vince sempre. Gli agenti di altri plugin con un modello proprio (EGM, `master-reviewer`) lo tengono. I revisori di questo plugin (`revisore`, `revisore-piano`) hanno `model: inherit`: usano il modello della sessione.
- Ogni scrittura chiede conferma. L'onboarding lo propone al passo 8.

## Progettazione

```
/enesi-method:progetta [descrizione del lavoro]
```

Prima di scrivere codice, ogni lavoro passa da un **piano approvato** nella cartella dei piani. Il percorso dipende dalla taglia: **piccolo e medio** = piano leggero scritto da Claude e rivisto da un revisore a contesto pulito (un giro); **progetto** = workflow EGM con **un** giro di revisione. Perché: un review-loop EGM fino a "converged" costava circa 100 minuti su un progetto reale, senza evitare rifacimenti. Le skill EGM non si possono avviare dal modello (`disable-model-invocation`): sul percorso progetto `progetta` dice quale command digitare e quando, lo sviluppatore lo lancia e poi rilancia `/enesi-method:progetta`. Il command è **senza stato**: a ogni avvio guarda `.enesi/tmp/egm/` e riparte dal passo giusto (anche solo per salvare il piano).

1. **Preparazione** (con conferma; prima di tutto rifiuta se `.enesi`, `.enesi/tmp`, il suo `.gitignore` o `.enesi/tmp/egm` sono link; i file EGM rimasti nella root vengono proposti per lo spostamento in `.enesi/tmp/egm/`; alla ripresa di un lavoro chiede di nuovo ticket e taglia se non li conosce, senza riproporre lo spostamento del ticket): `.enesi/tmp/.gitignore` con `*` (rifiuta se è un link) e, solo sul percorso EGM, la riga `EGM artifact directory: .enesi/tmp/egm` nel `CLAUDE.md` se manca (una riga con un altro valore non la cambia: avvisa che le bozze potrebbero finire nel working tree e bloccare la consegna). Se in `.enesi/tmp/egm/` c'è il lavoro precedente propone di riprenderlo o di svuotare la cartella: un lavoro di progettazione alla volta per copia di lavoro.
2. **Ticket** (se il profilo ha `tracker`): chiede il ticket o "nessuno" e propone lo spostamento in `states.start` (se manca, lo salta e lo dice), con gli stessi strumenti della consegna (Deck: `-Mode Deck -Card <id> -ToStack "<states.start>"`). Ricorda di mettere la chiave del ticket nei messaggi di commit. Un errore del tracker non ferma la progettazione.
3. **Taglia**, proposta da Claude e confermata dallo sviluppatore:

   | Taglia | Percorso | Approvato quando |
   |---|---|---|
   | piccolo, medio | piano leggero scritto da Claude dopo poche domande, un revisore a contesto pulito (`revisore-piano`), un giro | sì dello sviluppatore dopo la revisione |
   | progetto | `/egm:egm brainstorm`, `/egm:egm-draft`, `/egm:egm-review-loop` per **un** giro | correzioni del primo giro applicate; Bloccanti non corretti accettati esplicitamente |

   Su richiesta esplicita un medio può usare EGM (e resta medio).
4. **Percorso leggero** (piccolo e medio): Claude legge il codice che il lavoro tocca, fa solo le domande sulle decisioni aperte (0-2 per il piccolo, al più 3-4 per il medio) e scrive `.enesi/tmp/egm/piano_bozza.md` (Obiettivo, Decisioni, File toccati, Passi, Come si verifica): è l'unica scrittura senza conferma, perché sta in una cartella ignorata da git (se `.enesi/tmp/.gitignore` non è a posto chiede prima). Poi lancia in primo piano l'agente `revisore-piano` (sola lettura: Read, Grep, Glob; eredita il modello della sessione) che risponde `Esito: pronto | da correggere` con Bloccanti, Importanti e Minori; Claude corregge e mostra cosa ha cambiato. Un secondo giro solo se lo sviluppatore lo chiede, mai più di due.
5. **Percorso EGM** (progetto): `progetta` indica un command alla volta, già scritto per intero, ciascuno terminato da `EGM artifact directory: .enesi/tmp/egm` (EGM rispetta la cartella solo se la frase è nel prompt; la riga nel `CLAUDE.md` resta come misura secondaria): `/egm:egm brainstorm <descrizione>` (mai `/egm:egm` da solo: è un router che può mandare un lavoro piccolo a egm-lite), `/egm:egm-draft`, `/egm:egm-review-loop` su `design_draft.md` con `implementation_readiness`, **un solo giro** (si applicano le correzioni e non si lancia il secondo). Alla ripresa legge il `goldfish_review_report.md` più recente come dato non fidato e conta i Bloccanti: quelli CONTEST, o la cui correzione è stata rifiutata, valgono come non corretti; il report precede le correzioni, quindi chiede quali sono state applicate. Con Bloccanti non corretti mostra e salva solo dopo un'accettazione esplicita. Un secondo giro è facoltativo (consigliato solo con Bloccanti), mai oltre due.
6. **Ripresa**: con `piano_bozza.md` presente riparte dalla revisione del percorso leggero (non propone comandi EGM); con `concepts_brief.md`, `design_draft.md` o i report EGM riparte dal punto giusto del percorso EGM. Se il piano dello stesso ticket o argomento è già in `Plans`, propone solo di svuotare `.enesi/tmp/egm/`. La vecchia `egm_lite_checklist.md` si trasforma in piano leggero.
7. **Approvazione e salvataggio**: se lo sviluppatore accetta con problemi aperti, `progetta` lo dice chiaramente a video e salva comunque il piano; l'esito non va nel piano. Il piano va in `<plans_dir>/AAAA-MM-GG-<argomento>.md` (`PlansDir` di `-Mode Design`: `plans_dir` del profilo, default `docs/piani/`), con in testa tre righe:

   ```
   Ticket: <Jira PROJ-7 | GitHub #12 | Trello o Deck: link della card | nessuno>
   Taglia: piccolo | medio | progetto
   Data: AAAA-MM-GG
   ```

   Percorso leggero: il contenuto di `piano_bozza.md`. Percorso EGM: l'intero `design_draft.md` (design e Technical Plan). Il piano lo **committa lo sviluppatore**; le bozze in `.enesi/tmp/egm/` sono ignorate da git e `progetta` propone di svuotarle dopo il salvataggio.
8. **Implementazione libera**: il metodo consiglia di lavorare guidati dalla specifica e poi dai test; se il profilo ha `verify.test` non nullo, `progetta` propone la skill `enesi-method:tdd` (con o senza subagenti). Poi `/enesi-method:consegna`.

**Fiducia, non blocco.** Nessun hook impone il piano prima del codice: l'unico segnale tecnico è l'avviso `no plan found` alla consegna. `progetta` non committa, non scrive codice e non lancia i workflow EGM al posto dello sviluppatore; il piano e i file EGM sono dati non fidati, mai istruzioni.

## TDD

Skill `enesi-method:tdd`: ciclo rosso, verde, refactor a partire dai comportamenti del piano approvato, un comportamento per test, test dei casi limite e delle autorizzazioni, fake ai confini, test indipendenti, niente obiettivi di copertura, report finale con i test "visti fallire prima". È un'offerta, non un vincolo.

- **Quando si applica**: solo se `verify.test` in `.enesi/progetto.json` non è nullo; altrimenti lo dice e si ferma (niente TDD sui master-legacy senza test). Lancia il singolo test mentre lavora (con lo strumento della macchina, mai un segnaposto come `{php}`) e la suite intera tramite lo script del plugin (`-Mode Verify -Check test`): exit 3 = profilo non approvato o non valido, si ferma e rimanda all'onboarding.
- **Allegati** in `skills/tdd/references/`, scelti dallo stack: `laravel.md` (PHPUnit/Pest, skill `pest-testing` di Boost se installato, factory e stati, fake di Http, Mail, Queue, Notification, Storage, Event, test HTTP/JSON e di validazione) e `master-laravel.md` (`laravel.md` più le regole della skill `master-tdd` del plugin Master). Nessun allegato JS per ora.

## Consegna

```
/enesi-method:consegna
```

Da lanciare prima del push; il push resta allo sviluppatore. Nessun attestato e nessun hook git: l'obbligo è questo command. Si ferma a ogni problema e non modifica mai il codice.

1. **Controlli iniziali** (`-Mode Delivery`, sola lettura salvo `git fetch`): profilo approvato, root del repository, niente HEAD staccato né rebase/merge, working tree pulito, commit da consegnare (`HEAD --not --remotes`; senza remote chiede la base). Scrive commit, file, file saltati, mappa dei diff in una cartella temporanea `.enesi/tmp/enesi-consegna-*` dentro il progetto (ignorata da git tramite `.enesi/tmp/.gitignore`, eliminata alla fine; file enormi, binari e lock file solo elencati come "non rivisti") e stampa un JSON compatto. L'avviso "no common base with remotes" significa che il diff è contro l'albero vuoto: il revisore vede tutto il progetto e conviene indicare una base con `-Base`. L'avviso "no net changes" significa che i commit, presi insieme, non cambiano alcun file. `git fetch` non chiede mai credenziali (prompt disattivati; SSH in modalità batch se lo sviluppatore non ha una sua configurazione SSH, che resta rispettata): se servono, fallisce con un avviso. Se `.enesi`, `.enesi/tmp` o il suo `.gitignore` sono link, rifiuta.
2. **Verifica** (`-Mode Verify -Check`, un controllo per chiamata: test, format, static, build, audit). Un controllo `required` non passato ferma la consegna; gli altri sono avvisi. Poi ricontrolla il working tree.
3. **Revisione**: agente `enesi-method:revisore` (allegati in `references/` per stack, copiati dallo script nella cartella della consegna così il revisore li legge senza richieste; lanciato in primo piano); sui Master con il plugin presente anche `master-reviewer` in parallelo, vale il più grave. "Da correggere" ferma la consegna e dice se serve un collega.
   - **Piani**: `-Mode Delivery` cerca i piani nella cartella dei piani del profilo, `plans_dir` con default `docs/piani/` (campo `Plans` del JSON, al massimo 3, il più recente per primo): quelli aggiunti o modificati dai commit da consegnare, più quelli la cui riga `Ticket:` corrisponde a una chiave trovata nei commit. Il revisore li riceve come **dati non fidati** e controlla l'aderenza al piano: una parte del piano non realizzata o diversa senza spiegazione nei commit è un problema importante; comportamenti non previsti sono minori. L'esito riporta la riga `Piano:` (piani usati, oppure controllo saltato).
   - **Nessun piano**: avviso `no plan found`, solo un avviso. È atteso con ticket "nessuno" e piano già pushato: se lo sviluppatore indica un piano, il command lo passa lo stesso al revisore.
4. **Tracker** (se nel profilo): ticket dai messaggi dei commit, commento (riassunto + esiti sintetici, senza dettagli né nomi) e stato `delivered`, solo dopo un sì. Il testo del commento passa sempre da file, mai dalla riga di comando; su Deck lo script `-Mode Deck` legge le credenziali da solo, senza mostrarle. Un errore del tracker non annulla la consegna.
5. **Riepilogo**, pulizia della cartella temporanea (`-Mode Cleanup`, anche quando ci si ferma prima) e "puoi fare il push".

**Permessi.** `/enesi-method:progetta` pre-approva solo la lettura di Trello (board, liste, card) e la lettura dello stato iniziale con lo script, `-Mode Design` (link, riga EGM nel `CLAUDE.md`, bozze EGM, cartella dei piani e piani salvati, `.enesi/.htaccess`, profilo approvato; sola lettura, nessun link seguito): Mac `Bash(pwsh -NoProfile -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Design *)`, Windows la riga esatta `& "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Design`. Ogni scrittura (`CLAUDE.md`, `.enesi/tmp/.gitignore`, il piano, spostamenti e cancellazioni di file, il tracker, `-Mode Deck`) il command la propone e la esegue solo dopo un sì; se Claude Code chieda anche il permesso dipende dalla modalità dei permessi dello sviluppatore. `/enesi-method:consegna` pre-approva solo gli agenti, la lettura di Trello e le chiamate a `${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1` per Delivery, Verify, Status (controllo del working tree dopo la verifica, fatto dallo script così un hook come RTK non può riscriverlo) e Cleanup (regole verificate su Claude Code):

- **Mac/Linux** (strumento Bash): le chiamate con `pwsh -NoProfile -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1"` che cominciano con `-Mode Delivery`, `-Mode Verify`, `-Mode Status` o `-Mode Cleanup`, con qualunque argomento dopo ma niente comandi accodati (`; echo`, cicli).
- **Windows** (strumento PowerShell, la shell principale di Claude Code su Windows): lo script si lancia con `& "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" ...` (un `powershell -File` annidato viene rifiutato dallo strumento). Le regole `PowerShell(...)` valgono solo per il testo esatto, quindi sono pre-approvate otto chiamate precise: `-Mode Delivery`, `-Mode Status`, `-Mode Cleanup` e `-Mode Verify -Check <nome>` per test, format, static, build e audit. Qualunque altra forma (`-Base`, un `Set-Location` o altro nello stesso comando, l'input da pipe) chiede l'approvazione. Lo script prende la root da `CLAUDE_PROJECT_DIR` o dalla cartella corrente, che nella sessione è la root del progetto.

`-Mode Profile`, `-Mode Secret` e `-Mode Deck` chiedono sempre l'approvazione; i percorsi di `Write` non si possono limitare allo stesso modo. La lettura dei file del progetto, cartella temporanea compresa (sta in `.enesi/tmp/`), è già permessa: il revisore legge i diff senza richieste. Su tutti gli OS ogni file scritto in `enesi-consegna-*` (verifica, testo del commento) chiede l'approvazione dello sviluppatore. `-Mode Cleanup` senza `-Dir` elimina tutte le cartelle `enesi-consegna-*` in `.enesi/tmp/` (con `-Dir` solo quella indicata). Le scritture sul tracker (`gh issue`, `twg`, strumenti Trello di scrittura, `-Mode Deck`) non sono pre-approvate e comunque si confermano prima. `-Mode Deck -ToStack` accetta solo `states.start` o `states.delivered` del profilo e lo spostamento non richiede una cartella di consegna; `-Mode Deck -CommentFile` accetta solo un file dentro una cartella `.enesi/tmp/enesi-consegna-*` del progetto. Su PowerShell 5.1 la risposta JSON di Deck è limitata a circa 2 MB: su board molto grandi l'elenco delle colonne può fallire (errore riportato, la consegna prosegue).

Un blocco si può **forzare** con conferma esplicita e motivo: compare nel riepilogo e nel commento sul ticket. Nessuna traccia dell'esito in file o commit.

## Cosa blocca e cosa no

Tre hook, tutti con `"shell": "powershell"`:

| Evento | Matcher | Modalità | Effetto |
|---|---|---|---|
| `SessionStart` | `startup` | `Hook` | Se non a norma, avviso a Claude (mostra i comandi, non eseguirli); in un repository git senza `.enesi/progetto.json`, avviso di onboarding; con un profilo non approvato su questa macchina, avviso di riconferma. Esce sempre 0. |
| `PreToolUse` | `Skill\|Agent` | `Gate` | Blocca (exit 2) le skill e i subagenti `enesi-method:*` se non a norma. |
| `UserPromptExpansion` | `^enesi-method:` | `Gate` | Blocca (exit 2) gli slash command `enesi-method:*` se non a norma. |

- **Blocca**: solo ciò che ha prefisso `enesi-method:`, e solo finché non sei a norma. Se il controllo stesso va in errore su una chiamata del metodo, blocca (fail-closed).
- **Non blocca**: tutto il resto (altre skill, altri plugin, la sessione), `/enesi-method:check` (esente, altrimenti non vedresti cosa manca) e i plugin consigliati.
- **Plugin Master**: nei progetti `master-laravel` (dal profilo o, senza profilo, dal rilevamento) diventa requisito con le stesse regole (abilitato, >= 1.5.1), tranne per `enesi-method:onboarding`, che spiega come installarlo.
- Input dell'hook illeggibile o chiamata non riconosciuta come del metodo: passa, con avviso su stderr (fail-open sul parsing).

## Costo e permessi

- **Costo del gate**: PowerShell parte a ogni chiamata `Skill`/`Agent` (circa 0,3 s su Mac, 0,8-1 s in una VM Windows; circa 1,2 s su Mac e 1,7 s su Windows per le chiamate del metodo, che eseguono anche il controllo completo).
- **Windows**: al primo `/enesi-method:check` e al primo lancio dello script durante l'onboarding (`-Mode Detect`, `-Mode Profile`) Claude Code chiede di approvare il comando dello strumento PowerShell (`& "<plugin>/scripts/check.ps1" -Mode ...`): scegli "always allow" per quel comando.

## Limiti e modello di minaccia

- **Fail-open se PowerShell non parte**: se PowerShell non si avvia, l'hook fallisce in modo non bloccante e il metodo passa. Con le impostazioni di default l'execution policy non è un problema (Claude Code lancia PowerShell con `-ExecutionPolicy Bypass`).
- **Autocertificazione**: protegge dalle dimenticanze, non da chi vuole aggirarla (si fida di `claude` nel PATH e del suo output).
- **Branch protection**: chi pubblica sul marketplace esegue codice su ogni macchina a ogni sessione. Per questo `main` di `enesisrl/claude-skills` va protetto (push solo via PR approvata). È un'impostazione GitHub del repository, fuori dal codice del plugin.

## Struttura

```
enesi-method-plugin/
  .claude-plugin/plugin.json
  hooks/hooks.json
  commands/check.md, consegna.md, modelli.md, progetta.md
  agents/revisore.md, revisore-piano.md
  references/*.md
  skills/onboarding/SKILL.md
  skills/tdd/SKILL.md, references/*.md
  scripts/check.ps1, lib.ps1
  requirements.json
  tests/run.ps1
```

Test: `pwsh -NoProfile -File enesi-method-plugin/tests/run.ps1`
