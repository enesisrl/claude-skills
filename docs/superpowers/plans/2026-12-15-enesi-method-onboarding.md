# enesi-method fase 2a (onboarding): piano di implementazione

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** skill `enesi-method:onboarding` che rileva il tipo di sito, prepara `CLAUDE.md` e Laravel Boost, scrive il profilo di progetto con i comandi di verifica confermati e approvati, più avviso all'avvio e requisito condizionale del plugin Master.

**Architecture:** la logica deterministica (rilevamento, comandi candidati, validazione e scrittura del profilo, impronta approvata, risoluzione degli eseguibili) va in `scripts/lib.ps1`, esposta da `check.ps1` con due nuove modalità `Detect` e `Profile`; la parte che richiede giudizio e dialogo (analisi del sito, `CLAUDE.md`, Boost, Claude Code Setup) sta nella skill `skills/onboarding/SKILL.md`, che chiama lo script.

**Tech Stack:** PowerShell compatibile 5.1 / pwsh 7, hook Claude Code, JSON.

**Spec:** `docs/superpowers/specs/2026-12-15-enesi-method-onboarding-design.md` (fase 1: `docs/superpowers/specs/2026-12-15-enesi-method-requirements-design.md`)

## Global Constraints
- Sintassi PowerShell **5.1** (niente `??`, `?.`, ternario, `-AsHashtable`); output dello script **ASCII, inglese**; testi della skill e documentazione in **italiano con accenti**.
- Regole della fase 1 invariate: `Gate` 0/2 mai 1; `Hook` sempre 0 con il messaggio su **stdout**; un solo helper (`Invoke-External`) per i processi esterni, con timeout; dipendenze passate come parametri; programmi mai risolti dalla cartella corrente.
- Tipi: `master-laravel` = `private/artisan` **e** `enesisrl/laravel-master-core` in `require` di `private/composer.json`; `laravel` = `artisan` in root; `master-legacy` = `admin/config.inc`; altrimenti `other`. Ordine di valutazione in quest'ordine.
- Sito nuovo = nessun `.php`, `package.json`, `composer.json`, `artisan` nella root e in `private/`.
- Profilo `.enesi/progetto.json`, `schema: 1`; ogni controllo è `null` oppure `{ "cmd": [string...], "cwd": string, "required": bool }`; `cwd` relativo e dentro la root; `required: true` vietato su `null`; segnaposti ammessi nel primo elemento di `cmd`: `{php}`, `{composer}`, `{node}`, `{npm}`; chiavi di `verify`: `test`, `format`, `static`, `build`, `audit`. Scritto UTF-8 **senza BOM**.
- Impronta: SHA-256 del contenuto del file profilo, salvata in `<claudeHome>/enesi-method/approvati.json` con chiave = percorso assoluto della root. File locale `<claudeHome>/enesi-method/locale.json` (`tools` globali, `projects` per root). Risoluzione segnaposto: progetto → globale → nome dal PATH.
- Avviso all'avvio solo se la root contiene `.git` e manca `.enesi/progetto.json`; testo esatto `This project is not onboarded: run /enesi-method:onboarding.`
- Requisito condizionale: `master-laravel-enesi-plugin@enesi-master` >= `1.4.0` quando lo stack (profilo, altrimenti `Detect`) è `master-laravel`; non si applica alla chiamata `enesi-method:onboarding`.
- Boost: richiede PHP ^8.2 e `laravel/framework` installato (da `composer.lock`) >= 12.41.1; sui Master percorsi in `private/config/boost.php` (`guidelines_path`, `mcp_config_path`, `skills_path`) verso `dirname(base_path())`.
- Mai modificare progetti reali in `~/Web` nelle sonde e nei test: solo copie nello scratchpad.

## Review Focus
1. Progetto con `vendor/` assente (clone fresco): `Detect` non deve proporre `vendor/bin/pint`/`phpstan` come se esistessero, né andare in errore (Task 2).
2. `composer.json` o `package.json` malformati o con BOM: `Detect` segnala e prosegue, non lancia eccezioni (Task 2).
3. Profilo modificato a mano con `cwd` che esce dalla root (`..\..`) o percorso assoluto: `Profile` lo rifiuta (Task 3).
4. Percorsi con spazi e caratteri non ASCII nella root (`C:\Users\Enesi srl\...`) come chiave di `approvati.json` e come `cwd` (Task 4).
5. Sessione avviata in una sottocartella del repository: l'avviso usa la root del progetto (`CLAUDE_PROJECT_DIR`), non la sottocartella (Task 5).

---

### Task 1: Sonde (nessun codice del plugin)

**Files:**
- Modify: `docs/superpowers/specs/2026-12-15-enesi-method-probes.md` (nuova sezione "Sonde fase 2a")

- [ ] **Step 1 (Mac, copia):** copiare nello scratchpad un Master con Boost solo in `private/` (es. `~/Web/un-progetto-di-prova`, escluso `.git`; tenere `private/vendor` se presente), impostare in `private/config/boost.php` i tre percorsi Claude Code verso `dirname(base_path())`, lanciare `php private/artisan boost:install` (con il php di Dunebox se serve) e verificare: dove finiscono `.mcp.json`, linee guida, `.claude/skills`; contenuto di `.mcp.json`; `claude -p "List your MCP servers" --model haiku` dalla root della copia vede Boost. Annotare se `boost:install` è interattivo e quali opzioni non interattive esistono.
- [ ] **Step 2 (Mac):** dalla copia, `Invoke-External` lancia `vendor/bin/pint --test` con `cwd private` (percorso rooted) e `{php}` risolto: esito e tempo.
- [ ] **Step 3 (VM Windows, via `vmuser.sh`/`utmctl` come in fase 1):** copiare il repo del plugin Master (zip) e lanciare `install.ps1`; annotare cosa fallisce senza Git/Node e l'id in `claude plugin list`. Verificare come si lancia `vendor\bin\pint` (file senza estensione o `.bat`) con l'helper; se il PHP non è installato sulla VM, annotarlo e non installarlo.
- [ ] **Step 4:** registrare gli esiti; se Boost in root non funziona, **fermarsi** e riportare. Pulire le copie.
- [ ] **Step 5:** commit `docs: sonde fase 2a`.

### Task 2: Rilevamento del sito e comandi candidati

**Files:**
- Modify: `enesi-method-plugin/scripts/lib.ps1`
- Create: `enesi-method-plugin/tests/detect.tests.ps1` (crea fixture in cartelle temporanee)

**Interfaces:**
- Produces:
  - `Get-SiteInfo([string]$root) -> [pscustomobject]@{ Stack=[string]; RootApp=[string]; IsNew=[bool]; HasGit=[bool]; HasProfile=[bool]; LaravelVersion=[string]; Boost=[pscustomobject]@{ Installed=[bool]; RootConfigured=[bool] }; Candidates=[pscustomobject] (chiavi test/format/static/build/audit, valori come nel profilo); Warnings=[string[]] }`
  - `Get-LaravelVersion([string]$appDir) -> [string]` (versione di `laravel/framework` in `composer.lock`, senza `v`; `$null` se assente)

- [ ] **Step 1: test che falliscono**:
  - fixture `private/artisan` + `private/composer.json` con core in `require` → `Stack='master-laravel'`, `RootApp='private'`; core solo in `autoload` → non `master-laravel` (con `private/artisan` e senza `artisan` in root → `other`).
  - `artisan` in root → `laravel`, `RootApp='.'`; `admin/config.inc` → `master-legacy`; nient'altro ma un `.php` → `other`; cartella vuota → `IsNew=$true`.
  - candidati `master-laravel`: `test` = `cmd @('{php}','artisan','test')`, `cwd 'private'`, `required $true`; `audit` = `@('{composer}','audit')`, `cwd 'private'`, `required $true`; `format` solo se esiste `private/vendor/bin/pint` (`@('vendor/bin/pint','--test')`, required false), altrimenti `$null` con un warning che cita pint; `static` solo se esiste `private/phpstan.neon` o `.neon.dist` (`@('vendor/bin/phpstan','analyse')`); `build` solo se `private/package.json` ha `scripts.build` (`@('{npm}','run','build')`).
  - `laravel`: stessi candidati con `cwd '.'`.
  - `package.json` con `scripts.test` = `echo "Error: no test specified" && exit 1` → nessun candidato test npm; con un test reale e stack `other` → `test` = `@('{npm}','test')`, `cwd '.'`, required true.
  - `composer.lock` con `laravel/framework` `v12.41.1` → `LaravelVersion='12.41.1'`.
  - Boost: `private/config/boost.php` che contiene `dirname(base_path())` per `guidelines_path`, `mcp_config_path` e `skills_path` → `RootConfigured=$true`; `laravel/boost` in `composer.lock` → `Installed=$true`.
  - `composer.json` non valido → nessuna eccezione, `Warnings` non vuoto.
- [ ] **Step 2:** `pwsh -NoProfile -File enesi-method-plugin/tests/run.ps1` → FAIL.
- [ ] **Step 3:** implementare (letture con `-LiteralPath`, JSON in try/catch, BOM tollerato).
- [ ] **Step 4:** runner → PASS (anche i 53 test esistenti).
- [ ] **Step 5:** commit `feat(enesi-method): rilevamento del sito e comandi candidati`.
- [ ] **Step 6 (VM):** runner sotto Windows PowerShell 5.1 → PASS.

### Task 3: Profilo: validazione e scrittura

**Files:**
- Modify: `enesi-method-plugin/scripts/lib.ps1`
- Create: `enesi-method-plugin/tests/profile.tests.ps1`

**Interfaces:**
- Consumes: forma dei candidati del Task 2.
- Produces:
  - `Test-EnesiProfile($profile) -> [string[]]` (problemi; vuoto = valido)
  - `Write-EnesiProfile([string]$root, $profile) -> [string]` (percorso scritto; eccezione se `Test-EnesiProfile` non è vuoto)

- [ ] **Step 1: test che falliscono**: profilo valido → nessun problema; `schema` ≠ 1; `stack` fuori dalla lista; chiave `verify` sconosciuta; `cmd` stringa invece di array; `cmd` vuoto; segnaposto sconosciuto `{ruby}`; `cwd` `'..'`, `'../x'`, assoluto (`/x` e `C:\x`) → rifiutati; `required $true` su `null` → rifiutato; `Write-EnesiProfile` crea `.enesi/progetto.json` senza BOM (primi byte ≠ `EF BB BF`) e rileggibile identico.
- [ ] **Step 2–4:** RED, implementazione, GREEN.
- [ ] **Step 5:** commit `feat(enesi-method): validazione e scrittura del profilo`.

### Task 4: Impronta approvata e file locale

**Files:**
- Modify: `enesi-method-plugin/scripts/lib.ps1`
- Create: `enesi-method-plugin/tests/approval.tests.ps1`

**Interfaces:**
- Produces:
  - `Get-ProfileHash([string]$root) -> [string]` (SHA-256 esadecimale minuscolo del file; `$null` se manca)
  - `Save-ProfileApproval([string]$root, [string]$claudeHome)`
  - `Test-ProfileApproved([string]$root, [string]$claudeHome) -> [bool]`
  - `Resolve-ToolPath([string]$tool, [string]$root, [string]$claudeHome) -> [string]` (`tool` senza graffe: `php`, `composer`, `node`, `npm`)

- [ ] **Step 1: test che falliscono** (con `claudeHome` temporanea, root con spazio e `è` nel nome): salvata l'approvazione → `Test-ProfileApproved $true`; profilo modificato di un byte → `$false`; nessun file approvati → `$false`; approvati.json corrotto → `$false` senza eccezioni; `Resolve-ToolPath php` con `locale.json` `projects[root].php` → quel valore; solo `tools.php` → quello; niente → `'php'`; chiave di progetto confrontata sul percorso normalizzato (senza separatore finale).
- [ ] **Step 2–4:** RED, implementazione (scrittura UTF-8 senza BOM, cartella creata se manca), GREEN.
- [ ] **Step 5:** commit `feat(enesi-method): impronta del profilo approvato e file locale`.
- [ ] **Step 6 (VM):** runner sotto PS 5.1 → PASS.

### Task 5: Modalità Detect e Profile, avviso all'avvio, requisito condizionale Master

**Files:**
- Modify: `enesi-method-plugin/scripts/check.ps1` (`ValidateSet` con `Detect`, `Profile`; `Profile` legge il JSON da stdin)
- Modify: `enesi-method-plugin/scripts/lib.ps1` (`Invoke-EnesiCheck`)
- Modify: `enesi-method-plugin/requirements.json` (nuova sezione `conditional`)
- Create: `enesi-method-plugin/tests/onboarding-modes.tests.ps1`

**Interfaces:**
- Consumes: Task 2–4.
- Produces:
  - `requirements.json`: `"conditional": [ { "id": "master-laravel-enesi-plugin@enesi-master", "min": "1.4.0", "when_stack": "master-laravel", "not_for": ["enesi-method:onboarding"], "install": { "all": ["git clone https://github.com/enesisrl/master-laravel-claude-plugin", "then run install.ps1 (Windows) or install.sh (Mac) from that folder"] } } ]`
  - `Detect`: stdout = JSON di `Get-SiteInfo` (UTF-8), exit 0; root non leggibile → exit 1.
  - `Profile`: valida, scrive, salva l'approvazione; stdout `Profile written: <path>`; exit 0 / 1 con i problemi su stderr.

- [ ] **Step 1: test che falliscono**:
  - `Hook` a norma, root con `.git` e senza profilo → exit 0, stdout contiene esattamente `This project is not onboarded: run /enesi-method:onboarding.`; senza `.git` → stdout vuoto; con profilo → stdout vuoto.
  - `Check`/`Hook` su root `master-laravel` senza il plugin Master → problema `master-laravel-enesi-plugin@enesi-master : not installed` con le righe di installazione; su root `laravel` → nessun problema per quel plugin.
  - `Gate` su root `master-laravel` senza plugin Master: skill `enesi-method:demo` → exit 2; skill `enesi-method:onboarding` → exit 0 (se il resto è a norma).
  - lo stack del requisito viene dal profilo se c'è, altrimenti da `Get-SiteInfo`.
  - `check.ps1 -Mode Profile` con JSON valido su stdin → file scritto e approvato; con `cwd '..'` → exit 1, nulla scritto.
  - `check.ps1 -Mode Detect` → JSON parsabile con `Stack`.
- [ ] **Step 2–4:** RED, implementazione (la root viene da `CLAUDE_PROJECT_DIR`, poi `cwd` dell'hook, poi cartella corrente, come in fase 1), GREEN.
- [ ] **Step 5:** commit `feat(enesi-method): modalità Detect e Profile, avviso onboarding, requisito Master`.
- [ ] **Step 6 (VM):** runner sotto PS 5.1 → PASS; `Hook` reale tramite il wrapper di Claude Code (come in fase 1) su una cartella con `.git` senza profilo → stdout con l'avviso.

### Task 6: Skill di onboarding e documentazione

**Files:**
- Create: `enesi-method-plugin/skills/onboarding/SKILL.md` (nome `onboarding`, descrizione in italiano con frasi d'innesco: "onboarding del progetto", "prepara il progetto", "nuovo sito", "nuovo progetto Master")
- Modify: `enesi-method-plugin/README.md`, `README.md` (sezione enesi-method), `enesi-method-plugin/.claude-plugin/plugin.json` (versione `0.2.0`), `.claude-plugin/marketplace.json` (descrizione)

- [ ] **Step 1:** scrivere la skill seguendo gli 8 passi del design, con le invocazioni esatte dello script per OS (come `commands/check.md`: Windows `powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Detect`, Mac `pwsh -NoProfile -File ...`), il profilo passato a `-Mode Profile` via stdin, le regole di conferma (Boost, `composer require`, `.gitignore` di `.mcp.json`, nessuna riscrittura di `CLAUDE.md`), l'esecuzione di `/claude-code-setup:claude-automation-recommender`, la compilazione di `locale.json` quando `php` non è nel PATH, la procedura Boost-in-root confermata dal Task 1, e il riepilogo finale. Nessun comando di installazione eseguito senza conferma esplicita.
- [ ] **Step 2:** README: sezione "Onboarding del progetto" (cosa fa, file creati, `locale.json`, riconferma del profilo, requisito Master solo nei Master, approvazione PowerShell su Windows), versione 0.2.0 e changelog nel README principale.
- [ ] **Step 3:** verifica: JSON validi (`python3 -c "import json;..."` su plugin.json, marketplace.json, requirements.json); runner → PASS; `claude --plugin-dir enesi-method-plugin -p "/enesi-method:onboarding" --model haiku --max-turns 3` da una **copia** di un progetto nello scratchpad avvia il rilevamento.
- [ ] **Step 4:** commit `feat(enesi-method): skill di onboarding e documentazione`.

### Task 7: Verifica end-to-end (Mac e VM)

**Files:**
- Modify: `docs/superpowers/specs/2026-12-15-enesi-method-probes.md` (sezione "Verifica end-to-end fase 2a")

- [ ] **Step 1 (Mac, copie nello scratchpad):** onboarding completo su una copia di un Master Laravel (Boost portato in root, profilo scritto e approvato, `locale.json` col php di Dunebox, Claude Code Setup eseguito), su una copia di un Laravel puro e su una cartella vuota (sito nuovo: domanda Master e proposta `master-install`, senza eseguirlo). Avviso all'avvio su una copia con `.git` senza profilo. Gate: su una copia Master con il plugin Master disabilitato **solo nella copia** non è possibile senza toccare la config: verificare il ramo con i test e annotarlo.
- [ ] **Step 2 (VM):** suite PS 5.1 → PASS; `Detect` e `Profile` reali su una copia di un progetto; avviso all'avvio tramite Claude reale.
- [ ] **Step 3:** registrare gli esiti con le righe osservate; differenze dal design da segnalare.
- [ ] **Step 4:** commit `docs: verifica end-to-end fase 2a`.

### Task 8: Strumento di tracciamento nel profilo e nella skill (aggiunta successiva)

**Files:**
- Modify: `enesi-method-plugin/scripts/lib.ps1` (`Test-EnesiProfile`, `Write-EnesiProfile`, `Get-SiteInfo`)
- Create: `enesi-method-plugin/tests/tracker.tests.ps1`
- Modify: `enesi-method-plugin/skills/onboarding/SKILL.md`, `enesi-method-plugin/README.md`

**Interfaces:**
- Produces: chiave opzionale `tracker` nel profilo: `$null` oppure `{ type: 'jira'|'trello'|'github', ref: [string] non vuoto, url: [string] opzionale, states: $null oppure { start: [string] opzionale, delivered: [string] opzionale } }`; `Get-SiteInfo` aggiunge `TrackerHint` = `{ type='github'; ref='<owner>/<repo>' }` se `.git/config` ha un remote `origin` su github.com (https o ssh), altrimenti `$null`.

- [ ] **Step 1: test che falliscono**: profilo senza `tracker` → valido (retrocompatibile); `tracker` `$null` → valido; jira con `ref 'PROJ'` → valido; `type 'asana'` → problema; `ref ''` → problema; `states.start` non stringa → problema; `Write-EnesiProfile` scrive `tracker` in ordine stabile (dopo `verify`) e rilegge identico; `TrackerHint` da `.git/config` con `url = git@github.com:enesisrl/claude-skills.git` → `ref 'enesisrl/claude-skills'`; con `https://github.com/enesisrl/claude-skills` → stesso; remote non GitHub → `$null`.
- [ ] **Step 2–4:** RED, implementazione, GREEN (suite completa).
- [ ] **Step 5:** skill: nuovo passo tra profilo e Claude Code Setup, come da design sezione "Strumento di tracciamento": domanda, verifica dell'accesso (Jira con `twg` — mai il connettore MCP Atlassian — installazione ufficiale mostrata e non eseguita se manca, `twg doctor`, lettura del progetto; Trello con il connettore; GitHub con `gh auth status` e lettura del repository, proposta da `TrackerHint`), lettura degli stati disponibili e scelta di `start`/`delivered`, salvataggio tramite `-Mode Profile`; nella terza opzione (clone) verificare l'accesso al tracker già presente. README: sezione corrispondente.
- [ ] **Step 6:** commit `feat(enesi-method): strumento di tracciamento nell'onboarding`.
- [ ] **Step 7 (VM):** suite sotto PS 5.1 → PASS.
