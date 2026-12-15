# enesi-method fase 1 (verifica dei requisiti): piano di implementazione

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** plugin `enesi-method` che verifica i requisiti dello sviluppatore (EGM, Graphify, claude-code-setup), suggerisce i consigliati e blocca le skill/command/subagenti `enesi-method:*` finché non si è a norma, su Windows e Mac.

**Architecture:** un solo script PowerShell (`scripts/check.ps1`, sintassi 5.1) con tre modalità (`Check`, `Hook`, `Gate`). La logica pura sta in `scripts/lib.ps1` (dot-sourced) ed è testata con un runner minimo senza dipendenze; la raccolta dei fatti (chiamate a `claude`, `graphify`, `rtk`, file system) sta in funzioni separate, sostituibili nei test. Gli hook (`SessionStart`, `PreToolUse`, `UserPromptExpansion`) chiamano lo script con `"shell": "powershell"`.

**Tech Stack:** Windows PowerShell 5.1 / PowerShell 7 (`pwsh` su Mac), hook dei plugin Claude Code, JSON.

**Spec:** `docs/superpowers/specs/2026-12-15-enesi-method-requirements-design.md`

## Global Constraints
- Sintassi PowerShell compatibile **5.1** (niente `??`, `?.`, ternario, `-Parallel`, `ConvertFrom-Json -AsHashtable`). Output dello script solo **ASCII**.
- Tutti gli hook con `"shell": "powershell"`.
- Exit code: `Check` 0 = a norma / 1 = no; `Hook` **sempre 0**; `Gate` 0 = lascia passare / **2** = blocca. `Gate` non esce mai 1.
- Requisiti per **id completo**: `egm@egm` >= `0.2.0`; `claude-code-setup@claude-plugins-official` >= `1.0.0`; graphify qualsiasi versione. Solo i **consigliati** si cercano per nome con qualsiasi marketplace (`<nome>@*`).
- Abilitato = almeno una voce `enabled: true`. Versione = **tutte** le voci >= minima, confrontando solo `X.Y.Z`; se non leggibile = non a norma. `projectPath` e `projectEnabled` ignorati (solo `projectPath` e `scope` servono a costruire il comando di rimozione).
- Ogni programma esterno (`claude`, `graphify`, `rtk`) si lancia con **un solo helper** con timeout, che restituisce stdout, stderr ed exit code. Niente variabili d'ambiente di test nel codice di produzione: le dipendenze si passano come parametri.
- Prefissi del metodo: `["enesi-method:"]`; esente: `["enesi-method:check"]`.
- Cartella del progetto: `$env:CLAUDE_PROJECT_DIR`, poi campo `cwd` dell'input dell'hook, poi cartella corrente. Mai `git rev-parse`.
- Home: `$env:CLAUDE_CONFIG_DIR` se impostata (è già la cartella `.claude`), altrimenti `$HOME/.claude` / `$env:USERPROFILE\.claude`.
- `graphify install` solo nell'installazione da zero, **mai come rimedio al drift**. Mai `curl | bash` né `irm | iex`.
- Testi dell'output in **inglese** (vincolo ASCII: l'italiano senza accenti è peggio). Decisione da confermare col CTO. Mai eseguire installazioni: solo mostrarle. L'avviso a Claude dice di non eseguirle.
- Consigliati mai bloccanti, mostrati solo in `Check`.

## Review Focus
1. Hook su Windows dove PowerShell blocca lo script per execution policy: il metodo deve risultare bloccato o il limite documentato (Task 2, Task 7).
2. `claude` lento o bloccato: la chiamata ha un timeout e in `Gate` porta a exit 2, non a un'attesa infinita (Task 5).
3. Input dell'hook vuoto o non JSON (es. `claude -p` senza stdin): `Gate` esce 0 con avviso, non blocca tutto (Task 4).
4. Percorsi con spazi o caratteri non ASCII nella home (`C:\Users\Mario Rossi`): controllo della skill graphify corretto (Task 5).
5. Nessun plugin installato (`claude plugin list --json` restituisce `[]`) e JSON con un solo oggetto (PowerShell 5.1 non lo tratta come array): niente eccezioni, esito "non a norma" (Task 3).

---

### Task 1: Sonda sul Mac con un plugin usa-e-getta (nessun codice del plugin)

**Files:**
- Create: `docs/superpowers/specs/2026-12-15-enesi-method-probes.md` (esiti)
- Scratch (non committato): cartella nel scratchpad con un plugin di prova

- [ ] **Step 1:** creare nel scratchpad un plugin `probe-method` con `.claude-plugin/plugin.json`, una skill `skills/hello/SKILL.md`, un command `commands/ping.md`, un agente `agents/watcher.md`, e `hooks/hooks.json` con tre hook `"shell": "powershell"` (`SessionStart`, `PreToolUse` matcher `Skill|Agent`, `UserPromptExpansion` matcher `probe-method:ping`) che scrivono in un log l'input JSON, `$PSVersionTable.PSEdition`, `$env:CLAUDE_PROJECT_DIR` ed eseguono `& "${CLAUDE_PLUGIN_ROOT}/x.ps1"` (che scrive "ROOT OK").
- [ ] **Step 2:** lanciare `claude --plugin-dir <cartella> -p "..." --model haiku < /dev/null` tre volte: chiedendo di usare la skill, digitando `/probe-method:ping`, chiedendo di lanciare il subagente.
  Expected nel log: stringhe esatte di `tool_input.skill`, `command_name`, `tool_name` e campo del tipo del subagente; "ROOT OK"; il matcher di `UserPromptExpansion` scatta solo per `probe-method:ping`.
- [ ] **Step 3:** con un plugin di prova installato in scope `local` in due cartelle, lanciare `claude plugin uninstall <id> --scope local` da una delle due e verificare quale voce sparisce. **Non** toccare le voci `egm` reali.
- [ ] **Step 4:** scrivere gli esiti nel file `...-probes.md`; se qualcosa contraddice il design (nomi, matcher, espansione di `${CLAUDE_PLUGIN_ROOT}`), fermarsi e riportarlo al CTO. Pulizia: disinstallare la voce di prova rimasta, rimuovere il marketplace di prova (`claude plugin marketplace remove`), cancellare la cartella; `claude plugin list --json` non deve più contenere il plugin di prova.
- [ ] **Step 5:** commit `docs: esiti sonda Mac enesi-method`.

### Task 2: Sonde sulla VM Windows (le esegue il CTO, con istruzioni)

**Files:**
- Create: `docs/superpowers/specs/2026-12-15-enesi-method-vm-probe.md` (istruzioni passo passo per la VM, comandi copiabili)
- Modify: `docs/superpowers/specs/2026-12-15-enesi-method-probes.md` (esiti VM)

- [ ] **Step 1:** scrivere le istruzioni: VM pulita (installer nativo, niente Node né Git); copiare il plugin di prova del Task 1 (zip); provare `claude plugin marketplace add enesisrl/claude-skills`; ripetere le tre prove del Task 1 con `--plugin-dir`; un hook che lancia un `.ps1` con e senza `-ExecutionPolicy Bypass`; misurare `claude plugin list --json`; verificare dove `graphify install` mette la skill; Superpowers senza Git Bash, Ponytail e Caveman senza Node; cosa fa PowerShell 5.1 con un comando nativo che scrive su stderr ed esce 0 (es. l'avviso di drift di `graphify --version`: con `$ErrorActionPreference='Stop'` può diventare un'eccezione); seconda passata con Claude Code via npm.
- [ ] **Step 2:** il CTO esegue e incolla i log; registrare gli esiti.
- [ ] **Step 3:** decisione: se l'hook PowerShell non parte o la policy blocca lo script e nessuna invocazione lo sblocca, **fermarsi**: la scelta del runtime si riapre col CTO. Altrimenti annotare l'invocazione dell'hook che funziona (inline `& "<root>/scripts/check.ps1"` oppure `powershell -NoProfile -ExecutionPolicy Bypass -File ...` come figlio) e usarla nel Task 7.
- [ ] **Step 4:** commit `docs: esiti sonde VM Windows enesi-method`.

### Task 3: Scheletro del plugin, configurazione e regole sui plugin

**Files:**
- Create: `enesi-method-plugin/.claude-plugin/plugin.json` (name `enesi-method`, version `0.1.0`, autore come `laravel-method-plugin/.claude-plugin/plugin.json`)
- Create: `enesi-method-plugin/requirements.json`
- Create: `enesi-method-plugin/scripts/lib.ps1`
- Create: `enesi-method-plugin/tests/run.ps1` (runner: dot-source di `lib.ps1` e dei file `tests/*.tests.ps1`, stampa PASS/FAIL per test, exit 1 se un test fallisce)
- Create: `enesi-method-plugin/tests/plugins.tests.ps1`
- Create: `.gitattributes` alla radice: `*.ps1 text eol=crlf` (salvo diverso esito del Task 2)

**Interfaces:**
- Produces:
  - `requirements.json`: `{ "plugins": [ {"id":"egm@egm","min":"0.2.0","install":{"all":["claude plugin marketplace add google/elephant-goldfish-model","claude plugin install egm@egm"]}}, {"id":"claude-code-setup@claude-plugins-official","min":"1.0.0","install":{"all":["claude plugin install claude-code-setup@claude-plugins-official"]}} ], "graphify": {"install":{"windows":["winget install astral-sh.uv","uv tool install graphifyy","graphify install"],"mac":["brew install uv","uv tool install graphifyy","graphify install"]},"upgrade":"uv tool upgrade graphifyy"}, "gate": {"prefixes":["enesi-method:"],"exempt":["enesi-method:check"]}, "recommended": [ ...vedi Task 6... ] }`
    (`graphify install` compare solo nell'installazione da zero, mai come rimedio al drift.)
  - `Get-NumericVersion([string]$v) -> [version]` o `$null`
  - `Test-PluginRule([object[]]$entries, [string]$id, [string]$min) -> [pscustomobject]@{ Ok=[bool]; Problems=[string[]] }` (confronto sull'id completo; il comando di rimozione si costruisce dall'`id`, dallo `scope` e dalla `projectPath` della voce)
  - `Assert-Equal($expected, $actual, [string]$label)` in `tests/run.ps1`

- [ ] **Step 1: test che falliscono** in `plugins.tests.ps1`:
  - `Get-NumericVersion '0.2.0'` → `0.2.0`; `'1.0.0-b5b01ac4f889'` → `1.0.0`; `'b5b01ac4f889-abb48b51'` → `$null`.
  - nessuna voce `egm@*` → `Ok=$false`, problema contiene `not installed`.
  - voci egm `0.2.0` enabled `$false` e `0.2.0` enabled `$false` → `Ok=$false`, `not enabled`.
  - voci `0.2.0` enabled `$true` e `0.1.1` enabled `$true` con `projectPath='/x/emanuele'` → `Ok=$false`, problema contiene `0.1.1` e `/x/emanuele` e `claude plugin uninstall egm@egm --scope local` (forma esatta da Task 1 Step 3).
  - voce con versione illeggibile e abilitata → `Ok=$false`, `unreadable version`.
  - solo `egm@altro-marketplace` `0.3.0` abilitata → `Ok=$false`, `not installed` (vale l'id completo).
  - voce vecchia con `scope='user'` → il comando di rimozione è `claude plugin uninstall egm@egm --scope user` senza cartella.
  - lista vuota `@()` e un singolo oggetto non in array → nessuna eccezione, `Ok=$false`.
- [ ] **Step 2:** `pwsh -NoProfile -File enesi-method-plugin/tests/run.ps1` → FAIL (funzioni non definite).
- [ ] **Step 3:** implementare le due funzioni in `lib.ps1` (forzare gli array con `@(...)`; id spezzato su `@`).
- [ ] **Step 4:** stesso comando → tutti PASS.
- [ ] **Step 5:** commit `feat(enesi-method): scheletro, requirements.json e regole sui plugin`.
- [ ] **Step 6 (VM, il CTO):** `powershell -NoProfile -ExecutionPolicy Bypass -File tests\run.ps1` sotto Windows PowerShell 5.1 → PASS. Se fallisce per sintassi, correggere prima di andare avanti.

### Task 4: Riconoscimento delle chiamate del metodo (gate)

**Files:**
- Modify: `enesi-method-plugin/scripts/lib.ps1`
- Create: `enesi-method-plugin/tests/gate.tests.ps1`

**Interfaces:**
- Consumes: sezione `gate` di `requirements.json`.
- Produces: `Get-GateTarget([string]$hookInputJson, [string[]]$prefixes, [string[]]$exempt) -> [pscustomobject]@{ IsMethod=[bool]; Name=[string]; Warning=[string] }`
  Legge `tool_input.skill` (PreToolUse/Skill), il campo del tipo di subagente (PreToolUse/Agent, nome da Task 1), `command_name` (UserPromptExpansion). Nomi dei campi da Task 1 Step 2.

- [ ] **Step 1: test che falliscono**:
  - `{"hook_event_name":"PreToolUse","tool_name":"Skill","tool_input":{"skill":"enesi-method:tdd"}}` → `IsMethod=$true`, `Name='enesi-method:tdd'`.
  - skill `superpowers:brainstorming` → `IsMethod=$false`.
  - command `enesi-method:check` (UserPromptExpansion) → `IsMethod=$false` (esente).
  - subagente del metodo (forma dal Task 1) → `IsMethod=$true`.
  - input `''` e `'non json'` → `IsMethod=$false`, `Warning` non vuoto.
- [ ] **Step 2:** runner → FAIL.
- [ ] **Step 3:** implementare `Get-GateTarget` (`ConvertFrom-Json` in try/catch).
- [ ] **Step 4:** runner → PASS.
- [ ] **Step 5:** commit `feat(enesi-method): riconoscimento delle chiamate del metodo`.

### Task 5: Raccolta dei fatti (claude, graphify, skill, drift)

**Files:**
- Modify: `enesi-method-plugin/scripts/lib.ps1`
- Create: `enesi-method-plugin/tests/facts.tests.ps1`

**Interfaces:**
- Produces:
  - `Invoke-External([string]$file, [string[]]$arguments, [string]$workingDir, [int]$timeoutSec) -> [pscustomobject]@{ Found=[bool]; TimedOut=[bool]; ExitCode=[int]; Stdout=[string]; Stderr=[string] }`: unico punto che lancia programmi esterni (`System.Diagnostics.Process`, stdout e stderr letti in modo asincrono per non bloccarsi, kill su timeout). Risolve l'eseguibile con `Get-Command` (shim di Windows come da Task 2). Programma assente → `Found=$false`, mai eccezione.
  - `Get-ClaudeHome() -> [string]` (regola dei Global Constraints)
  - `Get-PluginEntries([string]$projectDir, [scriptblock]$runner = ${function:Invoke-External}) -> [object[]]`: `claude plugin list --json`, timeout 20 s; eccezione su programma assente, timeout, exit ≠ 0 o JSON non valido.
  - `Test-Graphify([string]$claudeHome, [scriptblock]$runner = ${function:Invoke-External}) -> [pscustomobject]@{ Ok=[bool]; Problems=[string[]]; Warnings=[string[]] }`: `graphify --version` (timeout 10 s) esce 0; esiste `<claudeHome>/skills/graphify/SKILL.md`; se lo stderr contiene `warning: skill is from graphify` → `Warnings` con `uv tool upgrade graphifyy`, `Ok` resta `$true`.

- [ ] **Step 1: test che falliscono**:
  - `Invoke-External` con un processo figlio reale (`pwsh`/`powershell` `-Command "Start-Sleep 5"`) e timeout 1 → `TimedOut=$true` in meno di 3 s.
  - `Invoke-External` con un figlio reale che scrive su stderr ed esce 0 → `ExitCode=0`, `Stderr` contiene il testo, nessuna eccezione.
  - `Invoke-External` con un programma inesistente → `Found=$false`.
  - `Get-ClaudeHome` con `CLAUDE_CONFIG_DIR='/tmp/a b/.claude'` → quel percorso; senza → finisce con `.claude`.
  - `Get-PluginEntries` con un `$runner` finto che restituisce `Stdout='[]'` → array vuoto; `Stdout='non json'` → eccezione; `TimedOut=$true` → eccezione.
  - `Test-Graphify` con `claudeHome` = cartella temporanea con spazi e senza skill → `Ok=$false`, problema `graphify skill missing`.
  - `Test-Graphify` con `$runner` finto (exit 0, stderr con l'avviso di drift) e skill presente → `Ok=$true`, `Warnings` contiene `uv tool upgrade graphifyy` e non contiene `graphify install`.
- [ ] **Step 2:** runner → FAIL.
- [ ] **Step 3:** implementare le quattro funzioni.
- [ ] **Step 4:** runner → PASS.
- [ ] **Step 5:** commit `feat(enesi-method): raccolta dei fatti con timeout`.

### Task 6: `check.ps1` con le tre modalità, consigliati e messaggi per OS

**Files:**
- Create: `enesi-method-plugin/scripts/check.ps1` (`param([ValidateSet('Check','Hook','Gate')][string]$Mode = 'Check')`)
- Modify: `enesi-method-plugin/requirements.json` (sezione `recommended`)
- Modify: `enesi-method-plugin/scripts/lib.ps1`
- Create: `enesi-method-plugin/tests/modes.tests.ps1`

**Interfaces:**
- Consumes: tutte le funzioni dei Task 3-5.
- Produces:
  - `Invoke-EnesiCheck([string]$mode, [string]$hookInput, [string]$projectDir, [scriptblock]$runner = ${function:Invoke-External}, [string]$claudeHome = (Get-ClaudeHome)) -> [pscustomobject]@{ ExitCode=[int]; Stdout=[string]; Stderr=[string] }` (`check.ps1` la chiama, scrive su stdout/stderr ed esce con `ExitCode`). `rtk gain` passa dallo stesso `$runner` (timeout 10 s).
  - `recommended`: `[{"name":"ponytail","kind":"plugin","why":"diff minimi e risposte brevi","install":{"all":["claude plugin marketplace add DietrichGebert/ponytail","claude plugin install ponytail@ponytail"]},"needs":"node"}, {"name":"rtk","kind":"command","detect":"rtk gain","why":"comprime l'output dei comandi","install":{"windows":["winget install rtk-ai.rtk","rtk init -g"],"mac":["brew install rtk","rtk init -g"]}}, {"name":"caveman","kind":"plugin-or-skill","why":"risposte telegrafiche a richiesta","install":{"all":["claude plugin marketplace add JuliusBrussee/caveman","claude plugin install caveman@caveman"]},"needs":"node"}, {"name":"superpowers","kind":"plugin","why":"processi: brainstorming, piani, TDD, debug","install":{"all":["claude plugin install superpowers@claude-plugins-official"]},"windows":"<esito Task 2>"}]`

- [ ] **Step 1: test che falliscono** (con un `$runner` finto che risponde per `claude`, `graphify` e `rtk`, e `$claudeHome` temporanea):
  - `Check` tutto a norma → `ExitCode=0`; un requisito mancante → `ExitCode=1`, `Stdout` contiene il comando di installazione dell'OS corrente e non quello dell'altro OS.
  - `Check` mostra i consigliati assenti in una sezione `Recommended (optional)`; la loro assenza non cambia `ExitCode`.
  - `Hook` non a norma → `ExitCode=0`, `Stdout` contiene `do not run these commands` e non contiene la sezione dei consigliati; `Hook` a norma → `Stdout` vuoto.
  - `Gate` con skill non del metodo → `ExitCode=0` e il `$runner` non viene mai chiamato (il finto lancia eccezione se chiamato).
  - `Gate` con skill del metodo e non a norma → `ExitCode=2`, `Stderr` contiene il motivo e `/enesi-method:check`.
  - `Gate` con skill del metodo e `claude` che va in timeout o restituisce non JSON → `ExitCode=2`.
  - `Gate` con skill del metodo e solo l'avviso di drift di graphify → `ExitCode=0` (un avviso non blocca).
  - `Gate` con input non JSON → `ExitCode=0`, `Stderr` con l'avviso.
  - tutto l'output contiene solo caratteri ASCII.
- [ ] **Step 2:** runner → FAIL.
- [ ] **Step 3:** implementare `Invoke-EnesiCheck` e `check.ps1`; in `Gate` un `try/catch` esterno trasforma ogni eccezione successiva al riconoscimento in `ExitCode=2`. Il progetto si risolve come da Global Constraints. OS da `$IsWindows` se definito, altrimenti Windows (PowerShell 5.1 esiste solo lì).
- [ ] **Step 4:** runner → PASS su Mac (`pwsh`).
- [ ] **Step 5:** commit `feat(enesi-method): check.ps1 con modalita Check, Hook, Gate e consigliati`.
- [ ] **Step 6 (VM, il CTO):** runner dei test sotto Windows PowerShell 5.1 → PASS, prima di costruire gli hook.

### Task 7: Hook, command, marketplace e documentazione

**Files:**
- Create: `enesi-method-plugin/hooks/hooks.json`
- Create: `enesi-method-plugin/commands/check.md`
- Create: `enesi-method-plugin/README.md`
- Modify: `.claude-plugin/marketplace.json` (voce `enesi-method`, `source: ./enesi-method-plugin`)
- Modify: `README.md` (indice, installazione, tabella, sezione, albero, changelog)

- [ ] **Step 1:** `hooks.json`: `SessionStart` matcher `startup` → `-Mode Hook`; `PreToolUse` matcher `Skill|Agent` → `-Mode Gate`; `UserPromptExpansion` matcher sui command del metodo (forma verificata nel Task 1) → `-Mode Gate`. Tutti `"shell": "powershell"` con l'invocazione scelta nel Task 2.
- [ ] **Step 2:** `commands/check.md`: dice a Claude di lanciare, in base all'OS, `powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Check` (Windows) o `pwsh -NoProfile -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Check` (Mac), riportare l'output così com'è e **non** eseguire i comandi di installazione.
- [ ] **Step 3:** README del plugin: requisiti, consigliati, cosa blocca e cosa no, limite fail-open se PowerShell non parte, modello di minaccia, branch protection a cura del CTO.
- [ ] **Step 4:** verifica: `python3 -c "import json;json.load(open('.claude-plugin/marketplace.json'));json.load(open('enesi-method-plugin/hooks/hooks.json'));json.load(open('enesi-method-plugin/requirements.json'))"` → nessun errore; runner dei test → PASS.
- [ ] **Step 5:** commit `feat(enesi-method): hook, command /enesi-method:check e documentazione`.

### Task 8: Verifica end-to-end reale (Mac e VM)

**Files:**
- Modify: `docs/superpowers/specs/2026-12-15-enesi-method-probes.md` (esiti finali)

- [ ] **Step 1 (Mac):** `claude --plugin-dir enesi-method-plugin` da `Web/passaporto-prodotto`: `/enesi-method:check` mostra il blocco dovuto a `egm` 0.1.1 e il comando di rimozione; l'avviso di avvio compare; una skill di prova `enesi-method:*` (temporanea, non committata) viene bloccata; una skill di un altro plugin passa.
- [ ] **Step 2 (VM, il CTO):** stessa sequenza con `runner` dei test (`powershell -NoProfile -ExecutionPolicy Bypass -File tests\run.ps1` → PASS) e con gli hook reali.
- [ ] **Step 3:** registrare gli esiti; ogni differenza dal design va al CTO prima del rilascio.
- [ ] **Step 4:** commit `docs: verifica end-to-end enesi-method fase 1`.
