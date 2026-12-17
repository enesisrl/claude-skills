# enesi-method fase 2a: onboarding del progetto

## Intento
Prima di lavorare su un sito, esistente o nuovo, lo sviluppatore deve "onboardare" il progetto: capire che sito è, dare a Claude il contesto giusto (`CLAUDE.md`, Laravel Boost dove serve) e registrare in un **profilo di progetto** i comandi con cui il lavoro verrà verificato alla consegna (fase 2b). È la prima parte del metodo d'uso quotidiano, dopo la fase 1 (requisiti dell'ambiente). Decisione di progetto.

Fase 2 divisa in quattro design, in quest'ordine: **2a onboarding** (questo), 2b consegna con `/enesi-method:consegna`, senza attestato (verifica, revisore, commento sul ticket), 2c skill `tdd` e `progetta` con gli allegati per stack ricavati da `laravel-method`, 2d modifiche al plugin Master (rilasciate insieme all'eliminazione di `laravel-method`).

## Decisioni
- Approccio **A**: tutto nel plugin `enesi-method`, conoscenze per stack come allegati, riuso di EGM e del plugin Master.
- Onboarding **obbligatorio ma senza blocco**: se manca, **avviso all'avvio**.
- Profilo di progetto: lo script rileva lo stack e propone i comandi di verifica, **lo sviluppatore conferma**.
- Sito nuovo: stesso flusso; l'onboarding chiede se è un **Master Enesi** e in quel caso propone `master-install` (plugin Master).
- Plugin Master (`master-laravel-enesi-plugin@enesi-master`) **requisito solo nei progetti Master Laravel**.
- **Eseguire** Claude Code Setup (`/claude-code-setup:claude-automation-recommender`) durante l'onboarding.
- Laravel Boost obbligatorio sui progetti Laravel; sui Master Laravel deve funzionare **dalla root**. Su un Master con Boost solo in `private/`, **portarlo in root** come in `campo-dei-fiori`.
- Sicurezza del profilo: **riconferma se cambia** (vedi sotto).
- PHP sulle macchine dei colleghi: situazione **varia** → file locale per sviluppatore con il percorso degli eseguibili.

## Tipi di sito (rilevamento deterministico, nello script)
Verificati su `~/Web`:

| Tipo (`stack`) | Firma | Esempi |
|---|---|---|
| `master-laravel` | `private/artisan` e `enesisrl/laravel-master-core` nella sezione **`require`** di `private/composer.json` | un-progetto-di-prova, campo-dei-fiori, enesi-website |
| `laravel` | `artisan` nella root | un-progetto-laravel, rest-ene-si, testsecurity |
| `master-legacy` | `admin/config.inc` (Master vecchio PHP, v7) | gieffe.old |
| `other` | nessuna delle precedenti (JS, WordPress, PrestaShop, PHP generico…) | coastapp-cms, commesse |

- Ordine: master-laravel, laravel, master-legacy, other. Lo sviluppatore può correggere tipo e `root_app`.
- App in una sottocartella (es. `enesi-scope/laravel`, `gieffe.old/laravel-pim`) o pacchetti (`enesi-laravel-master-core`): `other` di default; lo sviluppatore può indicare tipo e sottocartella. Nessun rilevamento automatico in profondità in questa fase.

## Il flusso: skill `enesi-method:onboarding`
Invocabile come `/enesi-method:onboarding` e dal modello quando l'avviso lo suggerisce. Soggetta ai requisiti della fase 1, ma **esente dal requisito condizionale del plugin Master** (altrimenti su un Master senza plugin si bloccherebbe proprio la skill che spiega come installarlo).

1. **Sito nuovo o esistente.** Sito nuovo = nessun file di codice (`.php`, `package.json`, `composer.json`, `artisan`) nella cartella della sessione né in `private/`. Per un sito nuovo chiedere se è un Master Enesi; se sì: prima verificare il plugin Master (passo 3), poi proporre `master-install` **nella cartella della sessione** (è la root del progetto); poi proseguire dal passo 2. Per gli altri siti nuovi lo scaffolding è libero. Se la cartella non è un repository git, proporre `git init` (senza `.git` non c'è avviso all'avvio).
2. **Rilevamento** con lo script (`-Mode Detect`, sola lettura): tipo, `root_app`, file chiave, comandi candidati. Mostrarlo e farlo confermare.
3. **Plugin Master** (solo `master-laravel`): se non abilitato, mostrare come installarlo (clone di `enesisrl/master-laravel-claude-plugin` + `install.ps1` / `install.sh`, che registra il marketplace `enesi-master` e installa `master-laravel-enesi-plugin`) e saltare i passi che lo usano.
4. **`CLAUDE.md`** nella root: se manca, crearlo con un'analisi del sito (struttura, entry point, configurazione, comandi); se c'è, proporre solo le aggiunte mancanti senza riscriverlo. Sui `master-legacy` l'analisi è generica.
5. **Laravel Boost** (`laravel`, `master-laravel`), sempre con conferma dello sviluppatore perché modifica `composer.json` e la configurazione:
   - Requisiti: PHP ^8.2 e Laravel **installato** (da `composer.lock`) >= 12.41.1 o 13: altrimenti saltare Boost e dirlo (sui Master proporre `master-upgrade`).
   - Se manca: `composer require laravel/boost --dev` e `php artisan boost:install`, eseguiti nella cartella dell'app (`private/` sui Master).
   - Sui `master-laravel` (nuovo o già installato solo in `private/`): impostare in `private/config/boost.php` i percorsi di Claude Code verso la root come in `campo-dei-fiori` (`guidelines_path`, `mcp_config_path` = `dirname(base_path())`), **più `skills_path`** (oggi mancante anche lì), così `.mcp.json`, linee guida e `.claude/skills` stanno nella root e il server MCP parte come `php private/artisan boost:mcp` dalla root.
   - `.mcp.json` non va committato se contiene percorsi della macchina (es. il php di Dunebox): aggiungerlo a `.gitignore` in quel caso.
6. **Profilo di progetto** `.enesi/progetto.json` (committato), scritto dallo script (`-Mode Profile`) dopo la conferma; poi registrato come **approvato** per questo sviluppatore (vedi sicurezza).
7. **Claude Code Setup**: eseguire `/claude-code-setup:claude-automation-recommender` sul progetto e riportare le automazioni proposte; applicarle resta una scelta dello sviluppatore, una per una.
8. Riepilogo finale: cosa è stato fatto, cosa resta (es. Boost saltato), file da committare.

## Profilo di progetto `.enesi/progetto.json`
```json
{
  "schema": 1,
  "stack": "master-laravel",
  "root_app": "private",
  "verify": {
    "test":   { "cmd": ["{php}", "artisan", "test"],              "cwd": "private", "required": true },
    "format": { "cmd": ["{php}", "vendor/bin/pint", "--test"],     "cwd": "private", "required": false },
    "static": null,
    "build":  null,
    "audit":  { "cmd": ["{composer}", "audit"],                    "cwd": "private", "required": true }
  },
  "onboarded_with": "enesi-method 0.2.0"
}
```
- **Ogni comando è un array** (programma + argomenti) con la sua **cartella di lavoro** relativa alla root: niente stringhe di shell, niente `&&` (PowerShell 5.1 non lo accetta), nessuna ambiguità di quoting tra Windows e Mac. Verificato: `php private/artisan test` lanciato dalla root non trova `vendor`, quindi `cwd` è necessario.
- **Segnaposto `{php}`, `{composer}`, `{node}`, `{npm}`**: risolti sulla macchina dello sviluppatore dal file locale (sotto), altrimenti dal PATH. Così lo stesso profilo funziona su Mac (Dunebox) e Windows (XAMPP, Laragon, PATH…).
- I comandi proposti dallo script sono **solo quelli che esistono davvero**: es. `vendor/bin/pint` solo se presente (su un clone senza `vendor` proporlo con una nota), script npm solo se non sono segnaposto che escono con errore (in due Master `npm test` è il segnaposto di default).
- I tool PHP si lanciano con `{php}` come primo elemento (`["{php}","vendor/bin/pint","--test"]`, `["{php}","vendor/bin/phpstan","analyse"]`): su Windows `vendor/bin/pint` da solo non parte.
- `null` = controllo non disponibile; `required: true` con controllo `null` è vietato.
- Chiavi ammesse: `schema`, `stack`, `root_app`, `verify` (obbligatoria, oggetto), `tracker`, `onboarded_with` (stringa); dentro `tracker` solo `type`, `ref`, `board`, `url`, `states`; dentro `states` solo `start`, `delivered`. Le chiavi sconosciute sono rifiutate; un profilo scritto da un plugin più nuovo risulta quindi non valido per questa versione, e il requisito condizionale ricade sul rilevamento.
- Scritto in UTF-8 senza BOM, con fine riga LF. Se il contenuto è identico a quello già su disco (anche con CRLF), il file non viene riscritto.
- Nel JSON passato a `-Mode Profile` i caratteri non ASCII si scrivono come `\uXXXX` (lo stdin di Windows PowerShell non è UTF-8).

## Sicurezza: riconferma se il profilo cambia
Il profilo è committato, quindi chi fa push o un repository clonato potrebbe cambiare i comandi che la fase 2b eseguirà. Regola:
- Al termine dell'onboarding lo script salva **fuori dal repository**, nella home dello sviluppatore (`<home>/.claude/enesi-method/approvati.json`), l'impronta SHA-256 del profilo per quel progetto (chiave = percorso assoluto della root). L'impronta si calcola sui byte del file **senza i CR** (0x0D): un checkout con CRLF (git `autocrlf` su Windows) non revoca l'approvazione; ogni altra modifica sì.
- Prima di eseguire comandi del profilo (fase 2b) lo script ricalcola l'impronta: se è diversa o assente, **non esegue nulla**, mostra i comandi e chiede una nuova conferma esplicita.
- In questa fase si implementano il salvataggio e la funzione di confronto (con test); l'uso in esecuzione è della 2b.

## File locale per sviluppatore
`<home>/.claude/enesi-method/locale.json` (mai nel repository): percorsi degli eseguibili, globali o per progetto.
```json
{ "tools": { "php": "/Users/x/.dunebox/bin/php" },
  "projects": { "/Users/x/Web/un-progetto-di-prova": { "php": "/path/php8.3" } } }
```
Risoluzione di `{php}`: progetto → globale → `php` dal PATH. L'onboarding propone di compilarlo se `php` non è nel PATH o se trova un percorso specifico (es. in un `.mcp.json` esistente).

## Strumento di tracciamento (aggiunta successiva)
Durante l'onboarding (nuovo passo tra profilo e Claude Code Setup) chiedere se il progetto è tracciato su uno strumento esterno e se lo sviluppatore vuole collegarlo. Strumenti supportati: **Jira**, **Trello**, **GitHub Issues/Projects**, **Nextcloud Deck** (aggiunta successiva).
- **Verifica dell'accesso prima di collegare**, con lo strumento previsto per ciascuno:
  - Jira: **consigliata la CLI TWG** per risparmiare token; **la scelta resta allo sviluppatore**, che può usare il connettore MCP Atlassian (verifica: lettura del progetto indicato). Se sceglie TWG e `twg` manca, mostrare l'installazione ufficiale (eccezione approvata alla regola "mai `curl | bash`" per gli installer ufficiali; lo sviluppatore la esegue lui) e il login; verifica con `twg doctor` e una lettura del progetto indicato.
  - Trello: connettore Trello di Claude, lettura della board indicata.
  - GitHub: CLI `gh` (`gh auth status` e lettura del repository/progetto indicato). Il remote `origin` su GitHub può suggerire il repository.
  - Nextcloud Deck: **consigliata l'API REST ufficiale** di Deck (risparmio di token): base `<ref>/index.php/apps/deck/api/v1.0`, header `OCS-APIRequest: true` e `Accept: application/json`, HTTP basic con utente e **password per le app** di Nextcloud, con `curl` (Mac/Git Bash) o `Invoke-RestMethod` (PowerShell), senza mai scrivere la password nel testo del comando. Ammesso, a scelta dello sviluppatore, il server MCP della community `nextcloud-mcp-server` (cbcoutinho, via `uvx`). Verifica: `GET /boards`, scelta della board, poi `GET /boards/{id}/stacks` per le colonne (gli stati).
  - Se la verifica fallisce non si collega nulla: si spiega cosa manca e si prosegue.
- **Scelta da elenchi reali, mai a caso**: progetti e board Jira (TWG o connettore MCP), board dei workspace Trello, Project GitHub (`gh project list --owner <owner>`), board Deck; lo sviluppatore sceglie dall'elenco mostrato.
- **Salvataggio nel profilo** (committato, condiviso col team; mai credenziali): nuova chiave opzionale `tracker`, `null` oppure `{ "type": "jira"|"trello"|"github"|"deck", "ref": "<chiave progetto Jira | id board Trello | owner/repo | URL base https:// di Nextcloud>", "board": "<opzionale: board Jira, numero del Project GitHub, id della board Deck>", "url": "<link opzionale>", "states": { "start": "<stato di lavorazione>", "delivered": "<stato alla consegna>" } }`. Gli stati si scelgono tra quelli realmente disponibili letti durante la verifica (per Deck le colonne della board); facoltativi.
- **Credenziali Deck**: utente e password per le app solo in `<home>/.claude/enesi-method/secrets.json` (file separato da `locale.json`, che Claude legge e modifica), sotto `projects["<root>"].deck = { "user", "app_password" }`; mai nel repository, mai stampate nell'output o nei log. Le scrive solo `-Mode Secret` (JSON da stdin `{"deck":{"user":"...","app_password":"..."}}`), lanciato dallo **sviluppatore nel suo terminale**: Claude non lo lancia, non legge, non modifica e non stampa mai `secrets.json`. Su Mac/Linux il file è in modalità 600 prima della scrittura (su Windows sta nel profilo utente). Un `deck` trovato in `locale.json` viene spostato da `-Mode Secret`. Se la password finisce in chat è esposta: va rigenerata in Nextcloud. `Get-LocalSecret` rilegge `secrets.json` nello stesso processo che fa le chiamate; un file di 0 byte vale `{}`.
- **Uso (fasi successive, non qui):** collegare il lavoro al ticket (chiave del ticket nel messaggio di commit), commento sul ticket alla consegna con l'esito di verifica e revisione, cambio di stato all'inizio e alla consegna. Lo definisce la fase 2b.
- Ogni sviluppatore che clona usa le proprie credenziali: la terza opzione dell'onboarding ("configura questa macchina") verifica anche l'accesso al tracker del profilo.

## Avviso all'avvio (estensione della fase 1)
L'hook `SessionStart` (`-Mode Hook`) aggiunge due rami, stampati su stdout anche quando i requisiti sono a norma (caso in cui oggi tace) e anche quando il controllo dei requisiti va in errore:
- se la cartella del progetto **contiene `.git`** e **manca `.enesi/progetto.json`**: "This project is not onboarded: run /enesi-method:onboarding." Fuori dai repository nessun avviso;
- se il profilo **c'è ma non è approvato** su questa macchina (nuovo, cambiato dopo l'approvazione, o illeggibile; approvazione dello sviluppatore): "The project profile .enesi/progetto.json is new or changed and not approved on this machine: run /enesi-method:onboarding and choose 'configura questa macchina'." Vale anche fuori da un repository git.

Testi in inglese ASCII come il resto dello script; exit sempre 0; un errore nel calcolo dell'avviso non stampa nulla.

## Requisito condizionale del plugin Master
Se il profilo dice `stack: master-laravel` (o, senza profilo, `Detect` dice così), il plugin `master-laravel-enesi-plugin@enesi-master` diventa requisito con le regole della fase 1 (abilitato, tutte le voci >= minima `1.4.0` in `requirements.json`). Vale in `Check`, `Hook` e `Gate`, **tranne** per `enesi-method:onboarding` (esente). Installazione mostrata: clone + `install.ps1`/`install.sh` (nuovo campo `install` testuale in `requirements.json`, perché non è un `claude plugin install` diretto).

## Nuove modalità dello script
- `-Mode Detect`: sola lettura, stampa JSON (tipo, `root_app`, candidati, Boost presente/percorsi, `.git`, profilo presente).
- `-Mode Profile`: riceve il profilo confermato da stdin, lo valida (schema, chiavi ammesse, array, `cwd` dentro la root, nessun `required` su `null`), lo scrive (non se il contenuto è identico) e registra l'impronta approvata.
- `-Mode Secret`: riceve da stdin le credenziali Deck e le salva nel `secrets.json` dello sviluppatore, senza mai stamparle.
- Valgono le regole della fase 1 (PS 5.1, ASCII, un solo helper per i processi). Su Windows il lancio dello script dal tool PowerShell di Claude richiede approvazione (nota A della fase 1): da documentare anche per l'onboarding.

## Goals / non-goals / anti-goals
- Goals: skill di onboarding, `Detect`, `Profile`, impronta approvata, file locale, avviso all'avvio, requisito condizionale Master, test su Mac e VM Windows.
- Non-goals: eseguire verifica e consegna con `/enesi-method:consegna`, senza attestato (2b); nessun hook git, skill `tdd`/`progetta` (2c), modifiche al repo del plugin Master (2d), eliminazione di `laravel-method` (2d), rilevamento di app in sottocartelle.
- Anti-goals: bloccare il lavoro se manca l'onboarding; riscrivere un `CLAUDE.md` esistente; installare Boost o pacchetti senza conferma; far decidere al modello il tipo di sito senza lo script; eseguire comandi di un profilo non approvato.

## Approcci considerati (fase 2)
- **A (scelto)**: un plugin `enesi-method`, allegati per stack, riuso di EGM e plugin Master.
- B: nucleo + plugin per stack: più installazioni, metodo frammentato.
- C: nucleo minimo + plugin esterni: il TDD dipenderebbe da Superpowers, solo consigliato.

## Da verificare prima del codice (sonde)
1. **Boost in root su una copia** di un Master con Boost solo in `private/` (mai sul progetto reale): con i tre percorsi in `config/boost.php`, `boost:install` scrive in root? Il server MCP parte con `php private/artisan boost:mcp` dalla root e Claude lo vede? `skills_path` funziona? Riferimento già funzionante: `campo-dei-fiori` (senza `skills_path`).
2. Plugin Master installato con `install.ps1` sulla VM Windows: id in `claude plugin list`.
3. `{php}`/`vendor/bin/pint` su Windows: come si lancia `vendor/bin/pint` (file senza estensione o `.bat`) con l'helper esistente.

## Decisioni mie (da confermare)
- Nomi: `.enesi/progetto.json`, `<home>/.claude/enesi-method/approvati.json`, `<home>/.claude/enesi-method/locale.json`.
- Sito nuovo = nessun file di codice nella root e in `private/`; `master-install` nella cartella della sessione; proposta di `git init`.
- Avviso solo alla radice di un repository git; testo in inglese.
- Versione minima del plugin Master `1.4.0`.
- Comandi come array con `cwd` e segnaposto per gli eseguibili.

## Lasciato al realizzatore
Testo della skill e dei messaggi, struttura interna di `Detect`/`Profile`, casi di test.
