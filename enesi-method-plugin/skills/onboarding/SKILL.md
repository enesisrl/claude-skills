---
name: onboarding
description: >
  Onboarding di un progetto nel metodo Enesi, sito esistente o nuovo: rileva il tipo di sito con
  lo script, verifica il plugin Master sui Master Laravel, crea o integra CLAUDE.md, installa o
  porta in root Laravel Boost, scrive il profilo di verifica .enesi/progetto.json (con l'eventuale
  strumento di tracciamento Jira, Trello, GitHub o Nextcloud Deck), genera il grafo Graphify e lancia
  claude-automation-recommender. Usala quando lo sviluppatore chiede l'"onboarding del progetto",
  di "preparare il progetto", di partire da un "nuovo sito" o da un "nuovo progetto Master", o
  quando l'avvio segnala "This project is not onboarded" oppure "not approved on this machine"
  (profilo nuovo o cambiato: strada "configura questa macchina").
---

# Onboarding del progetto

Prepara il progetto della sessione per il metodo Enesi. La root del progetto è la cartella della sessione.

## Regole

- **Nessun comando di installazione o modifica senza conferma esplicita** dello sviluppatore: `git init`, `composer install`, `composer require`, `boost:install`, modifiche a `config/boost.php`, `.mcp.json`, `.gitignore`, `CLAUDE.md`, `locale.json`, rimozione di file. Mostra prima cosa farai, poi aspetta il sì.
- Il tipo di sito lo decide lo script, non tu. Lo sviluppatore può correggere tipo e `root_app`.
- `.enesi/progetto.json` non si scrive mai a mano: solo con `-Mode Profile` (passo 6).
- Un `CLAUDE.md` esistente non si riscrive: si propongono solo aggiunte.
- Credenziali mai nel profilo, nei comandi o nei messaggi. **Non leggere, non fare `cat`, non modificare e non stampare mai `secrets.json`** (`~/.claude/enesi-method/secrets.json`): lo scrive solo lo sviluppatore con `-Mode Secret` nel suo terminale. `locale.json` contiene solo i percorsi degli eseguibili.

## Come lanciare lo script

Lancia lo script **sempre dalla root del progetto, esplicitamente** (`<root>` = percorso assoluto):

- Mac: `cd "<root>" && pwsh -NoProfile -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Detect`
- Windows, strumento PowerShell: `& "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Detect` (niente `powershell -File` annidato: lo strumento lo rifiuta; lo script usa `CLAUDE_PROJECT_DIR` o la cartella corrente, quindi se la cartella corrente non è la root lancia prima, a parte, `Set-Location -LiteralPath '<root>'`; al primo lancio Claude Code chiede di approvare il comando: lo sviluppatore può scegliere "always allow")
- Windows, Git Bash: `cd "<root>" && powershell.exe -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Detect`

`-Mode Detect` è in sola lettura e stampa un JSON: `Stack` (`master-laravel`, `laravel`, `master-legacy`, `other`), `RootApp`, `IsNew`, `HasGit`, `HasProfile`, `LaravelVersion`, `Boost.Installed`, `Boost.RootConfigured`, `TrackerHint` (`{type,ref}` da `origin` su GitHub, o `null`), `Candidates` (`test`, `format`, `static`, `build`, `audit`: ognuno `{cmd, cwd, required}` oppure `null`) e `Warnings`.

`-Mode Profile` (lo lanci tu) e `-Mode Secret` (lo lancia solo lo sviluppatore) leggono un JSON da stdin. In quel JSON scrivi **ogni carattere non ASCII come `\uXXXX`** (es. `à` → `\u00e0`), su entrambi i sistemi. Forme:

```
# Mac
cd "<root>" && pwsh -NoProfile -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Profile <<'EOF'
{ ...profilo... }
EOF
```

```
# Windows, Git Bash
cd "<root>" && powershell.exe -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Profile <<'EOF'
{ ...profilo... }
EOF
```

```
# Windows, strumento PowerShell (dalla root, come Detect)
@'
{ ...profilo... }
'@ | & "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Profile
```

Dopo `-Mode Profile` controlla che `Profile written:` mostri `<root>/.enesi/progetto.json`. Se il percorso è un altro, cancella il file finito lì e la sua voce in `~/.claude/enesi-method/approvati.json`, poi rilancia dalla root.

## Passi

### 1. Sito nuovo o esistente

Lancia `-Mode Detect`. Se `HasProfile` è `true`, il progetto è già onboardato (tipico di un clone di un collega, o di un profilo cambiato da un collega). Proponi tre strade:
- **configura questa macchina e riconferma il profilo** (di solito la giusta su un clone): controlla PHP e `locale.json` (passo 2), il plugin Master (passo 3), le dipendenze, il database e la voce `laravel-boost` di `.mcp.json` (passo 5: "Dipendenze", "Sempre" e "Database"), l'accesso al `tracker` già presente nel profilo, se c'è (verifica del passo 7, credenziali Deck comprese, senza modificare il profilo; se fallisce, spiega cosa manca), poi mostra `.enesi/progetto.json` così com'è e, solo dopo un sì esplicito, passalo **invariato** a `-Mode Profile` (passo 6): lo script lo rivalida e registra l'approvazione per questo sviluppatore. Non ricostruirlo dai candidati: perderesti le modifiche del team. Niente pulizia di `private/` (passo 5) su questa strada. Se manca `.enesi/.htaccess` dove il passo 6 lo prevede (`master-laravel` con `root_app` = `private`, `master-legacy`), proponilo (passo 6, "Cartella dei piani e `.enesi/.htaccess`"): è un file nuovo da committare, il profilo resta invariato. Poi i modelli per ruolo (passo 8, scelta locale), il grafo Graphify (passo 9, punti 2-4: grafo e hook sono per macchina; la sezione di `CLAUDE.md` c'è già, rilanciare `graphify claude install` va bene ma proponi solo le modifiche) e il riepilogo (passo 11);
- **rifai l'onboarding**: tutti i passi, partendo dal profilo esistente: i suoi comandi e il suo `tracker` sono i valori proposti (non i candidati di Detect); mostra le differenze con i candidati e fai decidere voce per voce, così le modifiche del team non si perdono in silenzio. Il nuovo profilo sostituirà il vecchio;
- **lascia stare**: fermati.

Se `IsNew` è `true` (nessun file di codice nella root né in `private/`):
- chiedi se è un **Master Enesi**. Se sì: prima il passo 3 (plugin Master), poi proponi la skill `master-install` del plugin Master **nella cartella della sessione** (è la root del progetto). Dopo l'installazione rilancia `-Mode Detect` e prosegui dal passo 2.
- Se non è un Master, lo scaffolding è libero: chiedi allo sviluppatore cosa vuole creare, poi rilancia `-Mode Detect`.

Se `HasGit` è `false`, proponi `git init` (senza `.git` non c'è l'avviso all'avvio).

### 2. Rilevamento

Mostra il risultato in forma leggibile: tipo, `root_app`, versione di Laravel, stato di Boost, comandi candidati con la loro cartella, avvisi. Fallo confermare o correggere (tipo, `root_app`, comandi da togliere o aggiungere, `required`).

**PHP e `locale.json`.** I comandi usano i segnaposto `{php}`, `{composer}`, `{node}`, `{npm}`, risolti per ogni sviluppatore da `~/.claude/enesi-method/locale.json` (Windows: `%USERPROFILE%\.claude\enesi-method\locale.json`; mai nel repository), altrimenti dal PATH. Controlla `php -v`. Proponi di compilare il file se `php` non è nel PATH, se la sua versione non va bene per il progetto (`require.php` in `composer.json` dell'app) o se trovi un percorso specifico (es. il php di Dunebox nel `command` di un `.mcp.json` esistente). Forma: Se `locale.json` contiene una chiave `deck` (lasciata da una versione precedente), non mostrarne il contenuto: chiedi allo sviluppatore di lanciare `-Mode Secret` (passo 7), che la sposta in `secrets.json`.

```json
{ "tools": { "php": "/percorso/php" },
  "projects": { "/percorso/assoluto/root": { "php": "/percorso/php8.3" } } }
```

Se il file esiste già, aggiungi solo le voci mancanti. Da qui in poi, "il PHP risolto" è quello scelto così.

### 3. Plugin Master (solo `master-laravel`)

Controlla con `claude plugin list` che `master-laravel-enesi-plugin@enesi-master` sia abilitato e che ogni copia sia almeno alla versione `1.5.1` (minima in `requirements.json`, voce `conditional`). Se manca o è più vecchio, mostra l'installazione (la lancia lo sviluppatore):

```
git clone https://github.com/enesisrl/master-laravel-claude-plugin
cd master-laravel-claude-plugin
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1   # Windows
./install.sh                                                        # Mac
```

Gli installer del Master (dalla 1.5.1) non installano Figma né `tailwind-design-system` e non richiedono Node. Finché il plugin manca, salta i passi che lo usano (`master-install`, `master-upgrade`) e dillo nel riepilogo.

### 4. `CLAUDE.md`

- Se manca nella root: analizza davvero il sito (struttura delle cartelle, entry point, configurazione, come si avvia, comandi di test/build, convenzioni visibili nel codice) e proponi il testo; crealo dopo la conferma. Sui `master-legacy` l'analisi è generica.
- Se c'è: leggilo, proponi solo le aggiunte mancanti, una per una. Non riscriverlo e non riordinarlo.
- In entrambi i casi proponi anche la riga `EGM artifact directory: .enesi/tmp/egm` (misura secondaria: EGM la applica solo se la frase è nel prompt; la cartella `.enesi/tmp/egm`, fuori da git, la impone `/enesi-method:progetta`, che mette la frase in ogni command EGM), con conferma. Se c'è già una riga `EGM artifact directory` con un altro valore, non cambiarla: avvisa che le bozze EGM potrebbero finire nel working tree e bloccare la consegna.

### 5. Laravel Boost (solo `laravel` e `master-laravel`)

Ogni modifica qui tocca `composer.json` o la configurazione: chiedi conferma prima.

**Requisiti**: PHP risolto ^8.2 e `LaravelVersion` >= 12.41.1 (o 13). Se `LaravelVersion` è `null` (manca `composer.lock`) o i requisiti non ci sono, salta Boost e di' perché; su un Master proponi `master-upgrade` (plugin Master).

**Dipendenze**: se manca `<root_app>/vendor` (clone appena fatto), proponi `composer install` in `<root_app>` con il PHP risolto, con conferma, prima di ogni comando `artisan` o controllo di Boost. Se lo sviluppatore rifiuta, salta Boost e dillo.

**Database (Master)**: `boost:install` e il server `laravel-boost` avviano `artisan`, che si collega al DB del progetto (`private/.env`). Con il DB spento (es. Postgres di Dunebox) falliscono: `SQLSTATE... Connection refused`, oppure il server MCP risulta `failed`/`CONNECTION_CLOSED`. Prima di Boost chiedi allo sviluppatore di avviare i servizi. Non cambiare mai `DB_CONNECTION`, né sulla riga di comando né in `.env`.

**Agenti**: prima di `boost:install` mostra gli `agents` in `private/boost.json` (o `boost.json` nella root, se esiste) e proponi di tenere solo `claude_code`, salvo che il team usi anche gli altri. Dopo l'installazione elenca i file creati.

**`laravel`**: se `Boost.Installed` è `false`, nella root: `composer require laravel/boost --dev`, poi `<php> artisan boost:install -n --guidelines --skills --mcp`. Se il PHP risolto non è il `php` del PATH, metti il suo percorso assoluto nel `command` della voce `laravel-boost` di `.mcp.json`.

**`master-laravel`**: Boost deve funzionare dalla root. Se `Boost.RootConfigured` è `false`:
1. Se `Boost.Installed` è `false`, in `private/`: `composer require laravel/boost --dev` (con il PHP risolto, es. `<php> <composer> require ...` se serve).
2. In `private/config/boost.php` (se manca, `<php> artisan vendor:publish --tag=boost-config` in `private/`), nella chiave `'agents' => ['claude_code' => [...]]` (aggiungila se non c'è):
   - `guidelines_path` = `dirname(base_path()).'/CLAUDE.md'`
   - `mcp_config_path` = `dirname(base_path()).'/.mcp.json'`
   - `skills_path` = `'../.claude/skills'` (**relativo**: un percorso assoluto finisce dentro `private/`)
3. In `private/`: `<php> artisan boost:install -n --guidelines --skills --mcp`.
4. Riscrivi la voce `laravel-boost` di `.mcp.json` nella root (il default `php artisan boost:mcp` dalla root non parte), lasciando intatte le altre voci:
   ```json
   { "mcpServers": { "laravel-boost": { "command": "<php risolto, percorso assoluto>", "args": ["private/artisan", "boost:mcp"] } } }
   ```

**Sempre** (anche se `Boost.RootConfigured` o `Boost.Installed` sono `true`, ad esempio su un clone dove `.mcp.json` è in `.gitignore`): se Boost è installato, controlla che `.mcp.json` nella root esista e abbia la voce `laravel-boost` nella forma attesa (sui Master `command` = PHP risolto assoluto e `args` = `["private/artisan","boost:mcp"]`; sui `laravel` `args` = `["artisan","boost:mcp"]` con il PHP risolto). Se manca o è diversa, proponi di crearla o correggerla con il PHP risolto, lasciando intatte le altre voci.

Se `.mcp.json` contiene un percorso della macchina (sui Master il `command` è sempre un percorso assoluto della macchina), proponi di aggiungerlo a `.gitignore`. Avvisa lo sviluppatore che al primo uso Claude Code chiederà di approvare il server MCP del progetto; se `laravel-boost` risulta `failed`, avvia il DB e riconnetti con `/mcp`. Se Boost ha scritto linee guida in un `CLAUDE.md` che c'era già, mostra la differenza.

**Pulizia dei vecchi file Boost in `private/`** (solo Master, solo onboarding completo, mai su "configura questa macchina"). Quando la root funziona (`CLAUDE.md` della root con il blocco Boost, `.mcp.json` della root con la nuova voce `laravel-boost`, `.claude/skills/` della root popolata), proponi voce per voce, con conferma per ciascuna:
- `private/CLAUDE.md`, `private/AGENTS.md`: se tutto il contenuto non vuoto sta dentro `<laravel-boost-guidelines>…</laravel-boost-guidelines>`, proponi di cancellare il file; altrimenti proponi di togliere solo il blocco Boost e di portare la parte di progetto nel `CLAUDE.md` della root come aggiunte. Un file con contenuto di progetto non si cancella mai.
- `private/.mcp.json`: togli solo `mcpServers.laravel-boost`; cancella il file solo se non restano server. Gli altri server restano: di' allo sviluppatore che si caricano solo nelle sessioni avviate in `private/` (eventualmente proponi di spostarli nel `.mcp.json` della root).
- `private/.claude/skills/<nome>/`: togli solo le cartelle con lo stesso nome di una appena scritta da Boost in `.claude/skills/` della root.
- Altri file per agenti che Boost può aver scritto in `private/` (`.cursor/`, `.junie/`, `.github/copilot-instructions.md`, `GEMINI.md`): elencali e applica la stessa regola (solo il blocco o la voce di Boost).
- Non toccare mai `private/boost.json`, `private/config/boost.php`, `private/.ai/`, `private/.claude/settings*.json`, agenti e command.

### 6. Profilo di progetto

Componi il profilo con i dati confermati ai passi 2-5:

```json
{
  "schema": 1,
  "stack": "master-laravel",
  "root_app": "private",
  "plans_dir": "private/docs/piani",
  "verify": {
    "test":   { "cmd": ["{php}", "artisan", "test"], "cwd": "private", "required": true },
    "format": { "cmd": ["{php}", "vendor/bin/pint", "--test"], "cwd": "private", "required": false },
    "static": null,
    "build":  null,
    "audit":  { "cmd": ["{composer}", "audit"], "cwd": "private", "required": true }
  },
  "onboarded_with": "enesi-method 0.2.0"
}
```

- Chiavi ammesse: solo `schema`, `stack`, `root_app`, `plans_dir` (facoltativa), `verify` (obbligatoria), `tracker` (passo 7), `onboarded_with` (stringa). Lo script rifiuta le chiavi sconosciute.
- `plans_dir` deve avere le stesse maiuscole e minuscole della cartella in git (il confronto con i file della consegna distingue le maiuscole). È la cartella dei piani di `/enesi-method:progetta` (e di `master-upgrade` del plugin Master dalla 1.5.1): percorso relativo alla root con `/`, senza `..`, `.` né percorsi assoluti. Se manca vale `docs/piani`. Valore proposto: vedi sotto.
- Ogni comando è un array (programma + argomenti), `cwd` relativa alla root. Niente stringhe di shell né `&&`.
- I tool PHP si lanciano tramite `{php}`: `["{php}","vendor/bin/pint","--test"]`, `["{php}","vendor/bin/phpstan","analyse"]` (su Windows `vendor/bin/pint` da solo non parte).
- `timeout` (secondi, intero 1-3600, default 540) è opzionale in ogni controllo: oltre quel tempo il comando viene terminato con tutti i suoi processi figli.
- `null` = controllo non disponibile; `required: true` su `null` è vietato.

**Cartella dei piani e `.enesi/.htaccess`.** I piani e `.enesi/progetto.json` sono committati: se la root del repository è la document root del sito, il web li servirebbe (e in locale anche i diff in `.enesi/tmp/`). Proponi `plans_dir` in base a dove sta la web root:
- `master-laravel` con l'app in `private/` (`root_app` = `private`, il layout per hosting condiviso che `-Mode Detect` riconosce: la root è la web root): `"plans_dir": "private/docs/piani"` e `.enesi/.htaccess`.
- `master-laravel` con il layout classico (`root_app` = `.`, web root in `public/`, vecchi progetti v1/v2; `-Mode Detect` li vede come `laravel` e lo sviluppatore corregge il tipo): `plans_dir` si omette (vale `docs/piani`); `.enesi/.htaccess` non serve, proponilo come facoltativo.
- `master-legacy` (la root è la web root): `"plans_dir": "private/docs/piani"` se esiste una cartella `private/`, altrimenti `"plans_dir": ".enesi/piani"`; `.enesi/.htaccess` sempre (protegge anche `.enesi/piani`). Con `private/docs/piani` avvisa che i piani sono protetti solo se il server web nega già l'accesso a `private/`: fallo controllare allo sviluppatore, altrimenti usa `.enesi/piani`.
- altri tipi: `plans_dir` si omette (vale `docs/piani`), salvo che lo sviluppatore indichi che la root è la web root.

Se c'erano già piani in `docs/piani/`, elencali e proponi di spostarli nella nuova cartella, con conferma: `git mv` per i file tracciati, `mv` per gli altri.

`.enesi/.htaccess` si crea con conferma, con questo contenuto, e si committa:

```
# enesi-method: questa cartella non deve essere servita dal web
<IfModule mod_authz_core.c>
  Require all denied
</IfModule>
<IfModule !mod_authz_core.c>
  Order allow,deny
  Deny from all
</IfModule>
```

Se esiste già con un altro contenuto, non sovrascriverlo: mostra la differenza e proponi solo l'aggiunta mancante. Avvisa che con nginx il `.htaccess` non ha effetto: la cartella `.enesi/` (e quella dei piani, se è nella web root) va esclusa nella configurazione del server.

Mostra il profilo finale, chiedi conferma, poi passalo a `-Mode Profile` (vedi "Come lanciare lo script"). Lo script valida il profilo, scrive `.enesi/progetto.json` (se il contenuto è identico a quello già presente lascia il file com'è) e registra l'approvazione per questo sviluppatore (fuori dal repository). Se risponde `invalid profile: ...`, correggi e riprova; non scrivere il file a mano.

### 7. Strumento di tracciamento

Chiedi se il progetto è tracciato su Jira, Trello, GitHub Issues/Projects o Nextcloud Deck e se lo sviluppatore vuole collegarlo (facoltativo: se no, passa al passo 8). Se c'è un `TrackerHint` in `-Mode Detect` (remote `origin` su GitHub), proponi GitHub con quel `owner/repo`. **Verifica sempre l'accesso prima di collegare**; se la verifica fallisce non si collega nulla: spiega cosa manca e prosegui.

- **Jira**: consigliata la CLI **TWG** (risparmio di token); in alternativa, a scelta dello sviluppatore, il connettore MCP Atlassian (in tal caso verifica leggendo il progetto indicato con il connettore e prosegui). Con TWG leggi la skill `twg-setup` e segui la sua regola: **non lanciare tu** installazione, setup o login, mostra i comandi ufficiali (Mac e Windows) e lascia che li esegua lo sviluppatore (gli installer ufficiali TWG sono un'eccezione ammessa alla regola "mai `curl | bash`"). Se `twg` manca, mostra l'installazione; poi `TWG_AGENT_DEFAULTS=1 twg doctor` e la lettura del progetto indicato (chiave progetto, es. `PROJ`; vedi la skill `twg-jira`) per elencare gli stati dei workitem.
- **Trello**: con il connettore Trello di Claude (tool `mcp__claude_ai_Trello__*`, es. `trelloReadBoard`): leggi la board indicata (`ref` = id della board). Gli stati sono le sue liste.
- **GitHub**: `gh auth status`, poi `gh repo view <owner/repo>` (`ref` = `owner/repo`). Stati: `open`/`closed`, oppure i valori del campo Status di un Project (`gh project list --owner <owner>`) se lo si usa.
- **Nextcloud Deck**: `ref` = URL base di Nextcloud (`https://...`), `board` = id della board, stati = colonne (stack) della board. Consigliata l'API REST ufficiale di Deck (risparmio di token): base `<ref>/index.php/apps/deck/api/v1.0`, header `OCS-APIRequest: true` e `Accept: application/json`, HTTP basic con utente e **password per le app** di Nextcloud (Impostazioni personali › Sicurezza; mai la password di accesso). In alternativa, a scelta dello sviluppatore, il server MCP della community `nextcloud-mcp-server` (cbcoutinho, via `uvx`). Le credenziali vanno solo nel `secrets.json` dello sviluppatore (mai in `locale.json`), che le salva **lui** con `-Mode Secret` nel **suo** terminale (lo script non le stampa e su Mac/Linux mette il file in modalità 600): tu non lanci mai `-Mode Secret`, non metti mai la password in un comando e non leggi mai `secrets.json`. Dagli il comando con il percorso **assoluto** di `check.ps1` (nel suo terminale `${CLAUDE_PLUGIN_ROOT}` non esiste), da lanciare dalla root del progetto: Mac/Linux `cd "<root>" && pwsh -NoProfile -File "<percorso>/scripts/check.ps1" -Mode Secret`; Windows (finestra PowerShell) `Set-Location -LiteralPath '<root>'; powershell -NoProfile -ExecutionPolicy Bypass -File "<percorso>\scripts\check.ps1" -Mode Secret`. Lo script chiede l'utente Nextcloud e la password per le app (non mostrata mentre la scrive) e salva., così la password non finisce nella cronologia della shell. Se lo sviluppatore incolla la password in chat, dì che ormai è esposta e consiglia di generarne una nuova in Nextcloud (Impostazioni personali › Sicurezza) e revocare la vecchia. Per le chiamate leggi la password nello stesso processo con `Get-LocalSecret`, mai nel testo del comando (Mac: `cd "<root>" && LIB="${CLAUDE_PLUGIN_ROOT}/scripts/lib.ps1" pwsh -NoProfile -Command - <<'EOF' ... EOF`; Windows: nello strumento PowerShell, dalla root, dopo `$env:LIB = "${CLAUDE_PLUGIN_ROOT}/scripts/lib.ps1"`):
  ```powershell
  . $env:LIB
  $root = $env:CLAUDE_PROJECT_DIR; if (-not $root) { $root = (Get-Location).Path }   # same root as check.ps1
  $s = Get-LocalSecret $root (Get-ClaudeHome) 'deck'
  if ($s) {
    $h = @{ Authorization = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($s.user + ':' + $s.app_password)); 'OCS-APIRequest' = 'true'; Accept = 'application/json' }
    Invoke-RestMethod -Uri '<ref>/index.php/apps/deck/api/v1.0/boards' -Headers $h | Select-Object id, title
  } else { Write-Output "secret not found for ${root}: run -Mode Secret from the project root"; exit 1 }
  ```
  Verifica = elenco delle board (`GET /boards`); dopo la scelta, `GET /boards/<id>/stacks` (`Select-Object id, title`) per le colonne. `curl` va bene solo se legge le credenziali senza scriverle nel comando.

**Scegli sempre da elenchi reali, mai a caso.** Jira: elenca progetti e board visibili allo sviluppatore (con TWG i comandi esatti si scoprono con `twg jira --help`, o col connettore MCP se scelto), mostrali e fai scegliere il progetto (`ref`) e, se ha più board, la board (`board`: id o nome). Trello: elenca le board dei workspace dello sviluppatore (`trelloReadWorkspace`, `trelloReadBoard`) e fai scegliere. GitHub: se vuole un Project e non solo le Issues, elenca con `gh project list --owner <owner>` e fai scegliere (`board` = numero del Project). Deck: elenca le board e fai scegliere.

Dagli stati realmente letti lo sviluppatore sceglie `start` (lavorazione) e `delivered` (consegna), entrambi facoltativi. Componi `tracker`, mostralo e, dopo la conferma, rilancia `-Mode Profile` col profilo del passo 6 più la chiave:

```json
"tracker": { "type": "jira", "ref": "PROJ", "board": "42", "url": "https://...", "states": { "start": "In Progress", "delivered": "Done" } }
```

`type` è `jira`, `trello`, `github` o `deck`; `board`, `url` e `states` sono opzionali; altre chiavi sono rifiutate. Qui si collega e basta: commento e cambio di stato `delivered` li fa `/enesi-method:consegna`, con conferma.

### 8. Modelli per ruolo

Proponi la configurazione dei modelli per ruolo seguendo `${CLAUDE_PLUGIN_ROOT}/commands/modelli.md`. È una scelta locale dello sviluppatore: può saltarla e farla più tardi con `/enesi-method:modelli`.

### 9. Graphify

Graphify è un requisito del metodo (`/enesi-method:check`) ma non crea il grafo da solo. Tutti i comandi partono dalla root del progetto. Ogni scrittura e ogni comando chiede conferma. Se `graphify` non è nel PATH, salta il passo, di' perché e rimanda a `/enesi-method:check`.

Il grafo resta locale (non si committa). Claude lo conosce tramite una sezione di `CLAUDE.md` (committata) e gli hook di Claude Code di graphify (locali); i git hook locali lo tengono aggiornato. Dopo ogni comando `git status --short` deve mostrare solo le modifiche da committare previste (`.gitignore`, `CLAUDE.md`): se c'è altro, spiegalo e correggi.

1. **`.gitignore`**: deve contenere `graphify-out/`. Se manca, proponi di aggiungerlo (il file si committa).
2. **Grafo del codice**: `graphify update .` lo costruisce dal solo AST: niente modello, niente costi, pochi secondi. Scrive `graphify-out/` (`graph.json`, `graph.html`, `GRAPH_REPORT.md`, cache, manifest). Lancialo dopo il sì. Documenti, immagini e paper richiedono `/graphify --update`, che usa il modello e consuma token: citalo soltanto, non lanciarlo mai.
3. **Integrazione con Claude**: prima dell'install annota se `.claude/settings.json` esisteva e cosa conteneva (Read). Poi `graphify claude install`: scrive la sezione `## graphify` in `CLAUDE.md` (si committa) e registra in `.claude/settings.json` gli hook PreToolUse `Bash|Grep` e `Read|Glob` e SessionStart `compact`, con comando `<eseguibile assoluto> hook-guard ...`. Quei comandi contengono il percorso assoluto dell'eseguibile locale, quindi non vanno committati: sposta ogni voce di hook il cui comando contiene `hook-guard` da `.claude/settings.json` a `.claude/settings.local.json`, unendo e conservando tutte le altre chiavi di entrambi i file. Se `.claude/settings.json` non esisteva prima, o resta senza altro contenuto, cancellalo; se è tracciato da git, lascia invariato il resto del suo contenuto. Poi assicurati che `.claude/settings.local.json` non sia tracciato e sia ignorato, come al punto 4 di `${CLAUDE_PLUGIN_ROOT}/commands/modelli.md` (`git check-ignore`, altrimenti `git rev-parse --git-path info/exclude`).
4. **Git hook locali**: `graphify hook install` installa post-commit, post-checkout, post-merge e post-rewrite, che ricostruiscono il grafo in background. Registra anche un merge driver nella configurazione git locale e aggiunge a `.gitattributes` la riga `graphify-out/graph.json merge=graphify` (creando il file se serve). Il grafo non si committa: togli quella riga da `.gitattributes` e, se il file è stato creato solo per quella riga, cancellalo. Altrimenti il working tree resta sporco e `/enesi-method:consegna` non parte.

Sui Master dove la root del repository è la web root, `graphify-out/` sta nella web root: git lo ignora, quindi non arriva in produzione con git; non caricarlo via FTP.

### 10. Claude Code Setup

Esegui `/claude-code-setup:claude-automation-recommender` sul progetto. Mostra le proposte in un messaggio a parte, mai fuse col riepilogo. Poi chiedi con AskUserQuestion (multiSelect) quali applicare, con l'opzione "nessuna, le valuto dopo". Applica le scelte una alla volta, ciascuna con conferma, seguendo le convenzioni del progetto. Gli hook in `.claude/settings.json` del progetto si committano e girano su ogni macchina del team, Mac e Windows: niente percorsi assoluti della macchina e niente strumenti che su Windows di solito mancano (`jq`, `sh`, comandi Unix). Su Windows Claude Code esegue gli hook con Git Bash se c'è, quindi un hook portabile è un comando semplice (per esempio `php vendor/bin/pint` con il percorso relativo) oppure uno script PHP o Node del progetto. Se non si può fare portabile, mettilo in `.claude/settings.local.json` di chi lo vuole e dillo.

### 11. Riepilogo

Elenca:
- cosa è stato fatto (tipo di sito, `CLAUDE.md` con le aggiunte, compresa la riga `EGM artifact directory: .enesi/tmp/egm`, Boost, profilo, tracker, `locale.json`, modelli impostati o saltati, Graphify fatto o saltato, automazioni di Claude Code Setup applicate);
- cosa resta (es. Boost saltato e perché, plugin Master da installare, `master-upgrade` consigliato, automazioni di Claude Code Setup lasciate da parte, Graphify saltato e perché); sui Master ricorda che `laravel-boost` funziona solo con il DB del progetto acceso (se è `failed`: avvia il DB, poi `/mcp`);
- i file da committare: `.enesi/progetto.json`, `.enesi/.htaccess` (se creato), `CLAUDE.md` (anche per la sezione graphify), `.gitignore` (anche per `graphify-out/`), `private/composer.json` e `composer.lock`, `private/config/boost.php`, `.claude/skills/` di Boost. Non `.mcp.json` se contiene percorsi della macchina, mai `locale.json`, mai `.claude/settings.local.json` né `.claude/agents/Explore.md` dei modelli (restano locali); mai `graphify-out/` né modifiche di graphify a `.gitattributes`;
- i file da committare (rimozioni): quelli tolti dalla pulizia di `private/` del passo 5.
