# Esiti sonda Mac enesi-method (plugin usa-e-getta)

Data 2026-12-15, macOS, Claude Code con `claude --plugin-dir <cartella>`, plugin `probe-method` (skill `hello`, command `ping` e `other`, agente `watcher`), tre hook con `"shell": "powershell"`. Lanci con `-p ... --model haiku --max-turns 3 < /dev/null`.

## 1. `"shell": "powershell"` in `hooks/hooks.json` di un plugin
Accettato. `$PSVersionTable.PSEdition` = `Core` (pwsh 7.x). `SessionStart` scatta e scrive nel log.

## 2. Espansione di `${CLAUDE_PLUGIN_ROOT}` (ATTENZIONE, sfumatura rispetto al design)
Claude Code riscrive `${CLAUDE_PLUGIN_ROOT}` in `${env:CLAUDE_PLUGIN_ROOT}` (sintassi PowerShell) nel comando inline: va quindi risolta da PowerShell, non è sostituita come testo.
- Tra **apici singoli** NON viene espansa: `& '${CLAUDE_PLUGIN_ROOT}/x.ps1'` ha scritto nel log il testo letterale `ROOT=${env:CLAUDE_PLUGIN_ROOT}` e `x.ps1` non è partito (niente "ROOT OK").
- Tra **doppi apici** (forma del design) funziona: `& "${CLAUDE_PLUGIN_ROOT}/x.ps1"` ha scritto `ROOT OK` in ogni hook.
- Il design usa i doppi apici, quindi non lo contraddice; nel plugin vera non usare mai apici singoli attorno a questo percorso.

## 3. Stringhe esatte con namespace
Skill (PreToolUse, matcher `Skill|Agent`):
```json
{"hook_event_name":"PreToolUse","tool_name":"Skill","tool_input":{"skill":"probe-method:hello"},"permission_mode":"auto", ...}
```
Slash command (UserPromptExpansion, nessun PreToolUse):
```json
{"hook_event_name":"UserPromptExpansion","expansion_type":"slash_command","command_name":"probe-method:ping","command_args":"","command_source":"plugin","prompt":"/probe-method:ping", ...}
```
Subagente (PreToolUse):
```json
{"hook_event_name":"PreToolUse","tool_name":"Agent","tool_input":{"description":"...","prompt":"...","subagent_type":"probe-method:watcher","run_in_background":false}, ...}
```
Il campo del tipo di subagente è **`tool_input.subagent_type`**, con namespace `<plugin>:<agente>` (risolve la nota "da confermare" del design). Nessun campo `cwd`-dipendente oltre ai comuni: `session_id`, `cwd`, `prompt_id`, `tool_use_id`, `transcript_path`.

## 4. Matcher di `UserPromptExpansion` con namespace
Matcher `probe-method:ping`: scatta per `/probe-method:ping` (1 volta) e **non** scatta per `/probe-method:other` (0 righe `UPE`, il command risponde normalmente). Il matcher è quindi sul nome completo con namespace, come previsto.

## 5. exit 2 con plugin
Aggiunto `exit 2` in coda ai tre hook:
- `/probe-method:ping` bloccato; l'utente vede "This hook comes from the probe-method@inline plugin. Original prompt: /probe-method:ping" (con `--plugin-dir` l'id è `probe-method@inline`).
- Skill e Agent: bloccati, il modello riferisce di essere bloccato dall'hook.
- `exit 2` su SessionStart non ha effetto visibile (irrilevante per il design).

## 6. `CLAUDE_PROJECT_DIR`
Impostata negli hook di plugin: valore = cartella da cui parte `claude` (`.../probe/work`).

## 7. `claude plugin uninstall --scope local`
Marketplace di cartella locale (`claude plugin marketplace add <dir>`) funziona. Installato `probe-method@probe-mkt --scope local` in due cartelle (dirA, dirB): `claude plugin list --json` mostra **due voci** stesso id, `scope: "local"`, `projectPath` diverso.
`claude plugin uninstall probe-method@probe-mkt --scope local` lanciato da **dirA** ha rimosso **solo la voce di dirA** (restava dirB). Quindi con scope local disinstalla la voce del progetto corrente (cwd).

## Pulizia
Disinstallata anche la voce di dirB, `claude plugin marketplace remove probe-mkt`, cartella di prova cancellata. `claude plugin list --json` prima/dopo: stesso insieme (id + projectPath), 0 occorrenze di "probe"; `claude plugin marketplace list` identico a prima. Nessuna voce reale (egm ecc.) toccata.

## Contraddizioni col design
Nessuna sul piano dei nomi di campo, del matcher o dell'exit code. Sola cautela: punto 2 (apici).

## Note
- Haiku su prompt espliciti ha invocato skill/agente al primo tentativo; non è stato usato sonnet.
- Sonda eseguita con `permission_mode: auto`.

## Esiti VM Windows (pilotata da remoto)

Data 2026-12-15. Le sonde del documento `2026-12-15-enesi-method-vm-probe.md` sono state eseguite da un agente da remoto (UTM, Task Scheduler come utente "Enesi srl", senza `-ExecutionPolicy Bypass` sull'host), non da una persona alla console. Adattamenti: niente snapshot (i passi sono stati eseguiti in ordine senza ripristini), repo copiato come zip (`git archive HEAD`, spinto con `utmctl file push`, estratto in `%USERPROFILE%\enesi-probe\claude-skills`, quindi con uno spazio nel percorso), cartella di lavoro `%USERPROFILE%\enesi-probe\work`, lanci `claude -p ... --model haiku --max-turns 3` (haiku ha invocato skill e agenti al primo tentativo).

**Stato della VM (non pulita)**: Windows 11 Pro build 26200 (10.0.26200.0), **ARM64**, Windows PowerShell 5.1.26100.9974 (`Desktop`), lingua italiana. `pwsh`, `node`, `git`: assenti. Claude Code 2.1.347 nativo, installato dal controller in `%USERPROFILE%\.local\bin\claude.exe` (l'installer non ha aggiunto il PATH; lo ha fatto il controller). Execution policy `-List`: tutti gli ambiti `Undefined` (quindi effettiva `Restricted`). Preesistenti: un `%USERPROFILE%\.claude` con credenziali e cache plugin vecchi, account CodexSandbox, e plugin "synced" dall'account claude.ai (`seo-geo-aeo`, `code-analysis`, `engineering`, `cowork-plugin-management`, skill in `.claude\skills\synced`); i marketplace `anthropic-plugin-directory` e `claude-plugins-official` erano gia' configurati. Questi elementi non vanno a influire sui risultati sotto, ma la VM non e' "pulita" come richiesto.

### P1/P2 Preparazione e repo senza Git
- Installer nativo senza Node/Git: gia' fatto dal controller, `claude --version` = `2.1.347 (Claude Code)`; funziona (con la nota PATH sopra).
- Repo: `$R = C:\Users\Enesi srl\enesi-probe\claude-skills`; contiene `.claude-plugin, docs, laravel-method-plugin, perf-audit-plugin, security-report-plugin, seo-plugin, web-vuln-audit-plugin`; `docs\superpowers\probes` contiene `probe-method` e `probe-method-ps1`.
- `Get-Item ...\x.ps1 -Stream *` = solo `:$DATA`, **nessun Zone.Identifier** (file spinto da `utmctl`, non scaricato da browser: il caso Mark-of-the-Web non e' stato provato; anche `Invoke-WebRequest` non lo aggiunge).

### P3 `marketplace add` senza Git
- `claude plugin marketplace add enesisrl/claude-skills`: **fallito**, `EC=1`, testo: `Failed to add marketplace: Failed to clone marketplace repository: Command 'git' not found or is in an unsafe location (current directory)`. Stesso errore con URL `https://github.com/enesisrl/claude-skills.git` (e con un altro repo GitHub pubblico). L'errore cita Git. (Il tool non ha distinto "repo privato": fallisce prima del clone.)
- `claude plugin marketplace add "$R"` (cartella locale): **ok**, `EC=0`, `Successfully added marketplace: enesi-claude-skills (declared in user settings)`; `marketplace list` mostra `Source: Folder (...\claude-skills)`. Rimosso poi con `marketplace remove enesi-claude-skills` (`EC=0`), lista tornata come prima.

### P4 Le tre sonde con `--plugin-dir` (probe-method)
Log `%TEMP%\probe-method.log` (TEMP = `C:\Users\ENESIS~1\AppData\Local\Temp`). Righe, abbreviate:
```
SS ED=Desktop V=5.1.26100.9974 PD=C:\Users\Enesi srl\enesi-probe\work JSON={"session_id":...,"cwd":"C:\\Users\\Enesi srl\\enesi-probe\\work","hook_event_name":"SessionStart","source":"startup"}
ROOT=True
ROOT OK (x.ps1 partito)
PTU ... "hook_event_name":"PreToolUse","tool_name":"Skill","tool_input":{"skill":"probe-method:hello"} ...
ROOT=True
ROOT OK (x.ps1 partito)
UPE ... "hook_event_name":"UserPromptExpansion","expansion_type":"slash_command","command_name":"probe-method:ping","command_args":"","command_source":"plugin","prompt":"/probe-method:ping"}
ROOT=True
ROOT OK (x.ps1 partito)
PTU ... "tool_name":"Agent","tool_input":{"description":"Run probe watcher agent","prompt":"...","subagent_type":"probe-method:watcher"} ...
ROOT=True
ROOT OK (x.ps1 partito)
```
- 4a skill: bloccata (`PROBE BLOCCO PreToolUse`), `tool_input.skill = probe-method:hello`.
- 4b `/probe-method:ping`: bloccato, output `UserPromptExpansion operation blocked by hook: [...]: PROBE BLOCCO UserPromptExpansion  This hook comes from the probe-method@inline plugin.  Original prompt: /probe-method:ping`; `command_name = probe-method:ping`.
- 4c `/probe-method:other`: non bloccato, risposta `OTHER-PROBE`, nessuna riga `UPE` per `other`.
- 4d subagente: bloccato (`PROBE BLOCCO PreToolUse`), `tool_input.subagent_type = probe-method:watcher`.
- `CLAUDE_PROJECT_DIR` impostata = `C:\Users\Enesi srl\enesi-probe\work` (cartella di lancio).
- `${CLAUDE_PLUGIN_ROOT}` viene espanso come **testo** con il percorso Windows (si vede nel messaggio di blocco: `"C:\Users\Enesi srl\...\probe-method/x.ps1"`, barra mista), non come `${env:...}` come su Mac; funziona anche con spazi nel percorso tra doppi apici.

### P5 `.ps1` e execution policy
`Get-ExecutionPolicy -List` = tutti `Undefined`. Log `probe-ps1.log`:
```
PS1 evt=SessionStart tool=- form=A ED=Desktop V=5.1.26100.9974 PD=...\work
PS1 evt=SessionStart tool=- form=B ED=Desktop V=5.1.26100.9974 PD=...\work
PS1 evt=PreToolUse tool=Agent form=B ...
```
- Forma A (`& "${CLAUDE_PLUGIN_ROOT}/hook.ps1" -Form A; exit $LASTEXITCODE`) **parte** (SessionStart). Il primo tentativo su `Skill` era invalido (la skill `probe-method-ps1:nothing` non esiste nel plugin: `Unknown skill`, nessun hook). Ripetuto con una copia del plugin con una skill `nothing`: `PS1 evt=PreToolUse tool=Skill form=A` e la skill risulta **bloccata** (`PROBE-PS1 BLOCCO form=A`), quindi exit 2 propagato con A.
- Forma B (`powershell -NoProfile -ExecutionPolicy Bypass -File ...`) **parte**; su `Agent` l'agente e' **bloccato** (`PROBE-PS1 BLOCCO form=B`), exit 2 propagato.
- Perche' A parte con policy `Restricted`: Claude Code lancia gli hook `"shell": "powershell"` cosi' (letto da `[Environment]::CommandLine` dentro un hook):
```
C:\WINDOWS\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "<command>
; if (-not $?) { if ($LASTEXITCODE -eq 2) { exit 2 } }"
EP=MachinePolicy:Undefined,UserPolicy:Undefined,Process:Bypass,CurrentUser:Undefined,LocalMachine:Undefined | Effective=Bypass
```
  Fonte: log `%TEMP%\probe-ps1.log`, hook extra aggiunto a `SessionStart` di una copia del plugin `probe-method-ps1` (`ps1b`, con una skill `nothing`), Claude Code 2.1.347, lancio `--plugin-dir ps1b -p ... --model haiku`. Righe reali (prima esecuzione, riga `ENV`, e ripetizione che registra anche la variabile, riga `ENV2`):
```
ENV  ... -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "..." | EP=MachinePolicy:Undefined,UserPolicy:Undefined,Process:Bypass,CurrentUser:Undefined,LocalMachine:Undefined | Effective=Bypass
ENV2 ... | PSExecutionPolicyPreference=[Bypass] | EP=MachinePolicy:Undefined,UserPolicy:Undefined,Process:Bypass,CurrentUser:Undefined,LocalMachine:Undefined
```
  Evidenza lato helper, righe letterali: (1) mia, stessa esecuzione di ENV2, stampata dallo script lanciato con `vmuser.sh` (scheduled task, utente "Enesi srl", senza Bypass) prima di avviare `claude`: `helper env PSExecutionPolicyPreference=[]`. (2) Inventario del controller via `vmuser.sh`, prima delle sonde, script `whoami; ...; "PEP=$env:PSExecutionPolicyPreference"; Get-ExecutionPolicy -List`, output: `win-d0mk4o97isv\enesi srl` / `PEP=` (vuoto) / i cinque ambiti `Undefined`, Process compreso.
  Prova che il Bypass non viene dall'ambiente dell'helper: nel processo dell'helper (scheduled task) `$env:PSExecutionPolicyPreference` e' vuoto (`[]`), mentre nel processo dell'hook vale `Bypass`, quindi lo imposta Claude Code (insieme a `-ExecutionPolicy Bypass` sulla riga di comando); l'`Undefined` di tutti gli ambiti persistenti conferma che la macchina non ha policy permissive.
  Cioe' la policy a livello `Process` e' `Bypass` per l'hook, e Claude Code aggiunge in coda un blocco che propaga exit 2 (utile: anche senza `exit $LASTEXITCODE` il 2 di uno script non andrebbe perso).
- Controlli diretti fuori da Claude (host con policy `Restricted`):
  - `powershell -NoProfile -File hook.ps1` : **bloccato**, `EC=1`, `Impossibile caricare il file ...\hook.ps1. L'esecuzione di script e' disabilitata nel sistema in uso ... UnauthorizedAccess`.
  - `powershell -NoProfile -Command "& '...hook.ps1'"`: **bloccato** (`PSSecurityException`, `EC=1`).
  - `powershell -NoProfile -ExecutionPolicy Bypass -File hook.ps1` : parte (`EC=0`, riga `form=direct-bypass` nel log).
- Conclusione: dentro un hook di Claude Code la policy di default NON blocca i `.ps1` (A e B funzionano entrambe); la policy blocca solo chi lancia `powershell` fuori da Claude. I file non avevano Zone.Identifier, quindi non e' stato provato `RemoteSigned`+MOTW (ma con `-ExecutionPolicy Bypass` di Claude Code non dovrebbe contare).

### P6 Tempi
`claude plugin list --json` (3 lanci): 0,63 s / 0,55 s / 0,61 s. Avvio di `powershell.exe -NoProfile -Command "exit 0"`: 0,62 / 0,59 / 0,55 s. Il JSON e' valido, lista di oggetti (`seo-geo-aeo@synced`, ..., plugin `@builtin`); nessun avviso su stdout.

### P7 `claude` nel PATH
`Get-Command claude -All`: un solo risultato, `CommandType = Application`, `Source = C:\Users\Enesi srl\.local\bin\claude.exe`, `Version 2.1.347.0`, `.exe` da 333.506.720 byte (nessuno shim `.ps1`/`.cmd`, quindi nessun problema di policy per lanciarlo). PATH utente = `...\WindowsApps;C:\Users\Enesi srl\.local\bin` (aggiunto a mano dal controller).

### P8 `graphify install`
- `winget install --id astral-sh.uv -e` : ok (uv 0.13.15, **aarch64**), alias in `WinGet\Links`, richiede la VCRedist arm64 come dipendenza.
- `uv tool install graphifyy` : **fallito**, `EC=1`: uv sceglie cpython 3.15.3 e non c'e' wheel `tree-sitter==0.25.2` per win-arm64/cp315, quindi compila e manca il compilatore (`Microsoft Visual C++ 14.0 or greater is required`). Con `--python 3.12` : ok (`Installed 2 executables: graphify, graphify-mcp`, in `C:\Users\Enesi srl\.local\bin\graphify.exe`). Non e' un problema di graphify in se', ma di VM ARM64 + Python troppo nuovo: da ricordare nella documentazione.
- `graphify --version` : `graphify 0.9.130`, `EC=0`, nessun avviso su stderr (il drift non e' scattato).
- `CLAUDE_CONFIG_DIR` : vuoto. `graphify install`: `skill installed -> C:\Users\Enesi srl\.claude\skills\graphify\SKILL.md` e `references -> ...\.claude\skills\graphify\references`; ha anche **creato/modificato `C:\Users\Enesi srl\.claude\CLAUDE.md`**. Unico SKILL.md di graphify sotto il profilo: `%USERPROFILE%\.claude\skills\graphify\SKILL.md`.

### P9 PowerShell 5.1: stderr + exit 0 con `$ErrorActionPreference='Stop'`
Test eseguito senza console reale (processo figlio di un task nascosto), quindi "console" = pipeline catturata dal genitore:
```
RESULT mode=plain   OK exit=0
RESULT mode=merge   EXCEPTION: warn
RESULT mode=capture EXCEPTION: warn
```
Processo con `Start-Process -RedirectStandardOutput/-RedirectStandardError`: identico (`plain` OK con `warn` su stderr; `merge` e `capture` EXCEPTION). I modi che rompono sono quelli con `2>&1` sul comando nativo; senza `2>&1` e' innocuo. In 5.1 conviene non usare `2>&1` con `Stop`, oppure `$ErrorActionPreference='Continue'` attorno al comando nativo.

### P10 Superpowers senza Git Bash, Ponytail e Caveman senza Node (scope `local`, cartella `work`)
- `superpowers@claude-plugins-official` e `superpowers@anthropic-plugin-directory` : **falliti** senza Git (`Failed to clone repository: Command 'git' not found ...`, `EC=1`). Entrambi gli id esistono come marketplace, ma il plugin viene clonato da Git.
- `marketplace add DietrichGebert/ponytail` e `JuliusBrussee/caveman` : **falliti** per Git, come P3. ZIP `main.zip` scaricati con `Invoke-WebRequest` (nella VM), aggiunti come cartella: marketplace `ponytail` e `caveman`, `install ponytail@ponytail` e `install caveman@caveman` : ok (ponytail: "4 userConfig options not yet set"). Per Superpowers: ZIP di `obra/superpowers` aggiunto come cartella (marketplace `superpowers-dev`), `install superpowers@superpowers-dev --scope local` : ok (7.1.0).
- Debug (`--debug-file`, un turno), righe rilevanti:
  - `Git Bash not found; BashTool will be unavailable`.
  - Superpowers: `[ERROR] Hook failed to run (SessionStart:startup): Hook ""${CLAUDE_PLUGIN_ROOT}/hooks/run-hook.cmd" session-start" requires bash but Git Bash was not found. Install Git for Windows ...`. L'hook di sessione fallisce (errore non bloccante, la sessione risponde `ok`).
  - Ponytail: nessun errore; caricato come modulo hook "worker" (`hooks module ponytail@ponytail loaded (worker ...)`), non dipende da Node del sistema.
  - Caveman: hook `SessionEnd` `command -v node >/dev/null 2>&1 || exit 0; HOOK_ROOT=$(printf %s "${CLAUDE_PLUGIN_ROOT}" | sed ...); node ...caveman-stats.js --record` eseguito da PowerShell (non c'e' bash): `failed: ... Il token '||' non e' un separatore di istruzioni valido in questa versione` (ParserError di PowerShell 5.1), mostrato su stderr a fine sessione. Non e' un errore per node mancante, ma perche' un hook scritto per bash gira in PowerShell. Non bloccante.
- Le skill compaiono comunque: `ponytail:ponytail`, `ponytail:ponytail-audit/-debt/-gain/-help/-review`; `caveman:caveman`, `caveman:caveman-init`, `cavecrew`, `-commit`, `-compress` ecc.; `superpowers:*` (15 skill, `using-superpowers`, `brainstorming`, `writing-plans`, ...). Non e' stata aperta una sessione interattiva (errori visibili a schermo non verificati; verificati solo in `-p`/debug).

### P11
Non eseguito, nessun punto di ripristino (pass npm richiede Node e una VM pulita).

### Confronto Mac / VM
| Punto | Mac | VM Windows 11 ARM64, PS 5.1 |
|---|---|---|
| `"shell": "powershell"` accettato | si, `ED=Core` (pwsh 7) | si, `ED=Desktop` V=5.1.26100.9974 |
| `${CLAUDE_PLUGIN_ROOT}` | riscritto in `${env:...}`, apici singoli non espandono | espanso come testo, percorso Windows (barra mista), con spazi ok tra doppi apici; ROOT=True |
| `x.ps1` / `.ps1` da hook | parte | parte (policy `Restricted` sull'host, ma hook con `-ExecutionPolicy Bypass`) |
| `CLAUDE_PROJECT_DIR` | cartella di lancio | cartella di lancio |
| Skill / command / agent bloccati da exit 2 | si, `tool_input.skill`, `command_name`, `tool_input.subagent_type` (con namespace) | si, stessi campi e stesse stringhe |
| Controllo `/probe-method:other` | non bloccato | non bloccato (`OTHER-PROBE`) |
| `marketplace add owner/repo` | funziona | fallisce senza Git (`Command 'git' not found`); cartella locale ok |
| `plugin list --json` | non misurato | ~0,6 s |
| `claude` nel PATH | n/d | `claude.exe` (Application), nessuno shim |

### Risposte (a)-(i)
- (a) Si, l'hook `"shell": "powershell"` gira, con **Windows PowerShell 5.1** (`ED=Desktop`, `powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command ...`); non serve `pwsh`.
- (b) Si, `${CLAUDE_PLUGIN_ROOT}` e' espanso (ROOT=True) come percorso Windows letterale, anche con spazi.
- (c) No, la execution policy di default non blocca un `.ps1` lanciato da un hook: la forma A inline `& "...ps1"` e la forma B (`-ExecutionPolicy Bypass -File`) partono entrambe (A perche' Claude lancia gia' con Process=Bypass). La policy blocca invece lo stesso script lanciato a mano da un `powershell` fuori da Claude.
- (d) exit 2 blocca skill (`tool_input.skill`), slash command (`command_name`, evento `UserPromptExpansion`) e agente (`tool_input.subagent_type`), tutti con namespace `<plugin>:<nome>`; Claude Code aggiunge anche `if ($LASTEXITCODE -eq 2) { exit 2 }`.
- (e) `marketplace add` senza Git: fallisce per i repo GitHub (`Command 'git' not found`), funziona con cartella locale; anche `install` da marketplace GitHub fallisce senza Git.
- (f) `graphify install` mette la skill in `%USERPROFILE%\.claude\skills\graphify\SKILL.md` (e modifica `.claude\CLAUDE.md`); su ARM64 `uv tool install graphifyy` richiede `--python 3.12`.
- (g) PS 5.1 con `Stop`: comando nativo che scrive su stderr ed esce 0 e' innocuo da solo; con `2>&1` (modi `merge` e `capture`) lancia un'eccezione, sia in pipeline sia con processo reindirizzato.
- (h) Superpowers senza Git Bash: skill presenti ma l'hook SessionStart fallisce (`requires bash but Git Bash was not found`); Ponytail senza Node: nessun errore, skill presenti; Caveman senza Node: skill presenti, l'hook SessionEnd bash viene eseguito da PowerShell e da' un ParserError su `||` (non bloccante).
- (i) `claude plugin list --json` ~0,6 s; avvio di `powershell.exe -NoProfile` ~0,6 s.

### Altro / sorprese
- Utente "Enesi srl" => percorsi con spazio; funzionano.
- VM ARM64; `uv`/graphify: vedi P8.
- Lasciati installati: uv, graphify, plugin `ponytail`, `caveman`, `superpowers` (scope local per `enesi-probe\work`), marketplace `ponytail`, `caveman`, `superpowers-dev` (cartelle locali). Rimosso `C:\ProgramData\enesiprobe\repo.zip`.

### Residui sulla VM
Lasciati sulla VM, nessuna disinstallazione. I test successivi sulla VM (Task 8) partono da questo stato, non da una VM pulita.
- `uv` 0.13.15 (winget, aarch64) e `graphify` 0.9.130 (`uv tool install graphifyy --python 3.12`, in `%USERPROFILE%\.local\bin`, con Python 3.12 e cpython 3.15.3 scaricati da uv).
- Plugin in scope `local` per `%USERPROFILE%\enesi-probe\work`: `ponytail@ponytail`, `caveman@caveman`, `superpowers@superpowers-dev`.
- Marketplace da cartella locale (in user settings): `ponytail`, `caveman`, `superpowers-dev` (cartelle in `%USERPROFILE%\enesi-probe\{ponytail,caveman,sp}`). `enesi-claude-skills` e' stato rimosso.
- `%USERPROFILE%\.claude\CLAUDE.md`: **creato** da `graphify install` (CreationTime = LastWriteTime 2026-12-15 14:43:56, 228 byte; non esisteva prima). Contenuto: una sezione `# graphify` che dice che la skill `graphify` (`~/.claude/skills/graphify/SKILL.md`) va usata alla digitazione di `/graphify`. Inoltre `.claude\skills\graphify\` creata dallo stesso comando.
- Altro: cartelle `%USERPROFILE%\enesi-probe` (repo, `work`, `ps1b`, zip e log di debug, `stderr-test.ps1`), `C:\ProgramData\enesiprobe\out.txt`; user PATH con `.local\bin` (aggiunto dal controller) e alias winget di uv.

## Verifica end-to-end (Task 8)

Plugin caricato con `claude --plugin-dir <copia scratch>` (copia con `skills/demo`, `commands/demo.md`, `agents/demo.md` usa-e-getta, non committati), `-p ... --model haiku --max-turns 3`. Mac: Claude Code 2.1.327, da `Web/un-progetto-di-prova` (egm 0.1.1, non a norma). VM: Claude Code 2.1.347, da `%USERPROFILE%\enesi-probe\work` (stessa cartella per tutti i controlli; superpowers attivo li; egm e claude-code-setup non installati). Test suite sulla VM (`tests\run.ps1`): **Passed: 44 Failed: 0**.

Limite generale: tutti i controlli sono stati eseguiti in modalita `-p` (non interattiva); la TUI interattiva NON e' stata provata.

| # | Controllo | Mac | VM |
|---|---|---|---|
| 1 | `/enesi-method:check` mostra il blocco e il comando | ✅ `enesi-method requirements are NOT met:` / `  - egm@egm : version 0.1.1 is below 0.2.0 (scope local, path ~/Contenuti/utente); remove it with: cd "~/Contenuti/utente"; claude plugin uninstall egm@egm --scope local` | ⚠️ in `-p` lo script NON viene eseguito di default: serve `--allowedTools PowerShell` (nota A). Con il flag: `enesi-method requirements are NOT met:` / `  - egm@egm : not installed` / `  - claude-code-setup@claude-plugins-official : not installed` + comandi di install + consigliati (rtk) |
| 2 | Avviso SessionStart arriva a Claude | ✅ `SessionStart:startup hook success: enesi-method requirements are NOT met:` / `  - egm@egm : version 0.1.1 is below 0.2.0 (scope local, path ~/Contenuti/utente); remove it with: ...` | ✅ `SessionStart:startup hook success: enesi-method requirements are NOT met:` / `  - egm@egm : not installed` / `  - claude-code-setup@claude-plugins-official : not installed` |
| 3 | Skill `enesi-method:demo` bloccata col motivo | ✅ `PreToolUse:Skill hook error: [& ".../scripts/check.ps1" -Mode Gate; exit $LASTEXITCODE]: enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` | ✅ `PreToolUse:Skill hook error: [& "C:\Users\Enesi srl\e2e\enesi-method-plugin/scripts/check.ps1" -Mode Gate; exit $LASTEXITCODE]: enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` poi `  - egm@egm : not installed` ecc. e `This hook comes from the enesi-method@inline plugin.` |
| 4 | `/enesi-method:demo` digitato bloccato (UserPromptExpansion, matcher `^enesi-method:`) | ✅ `UserPromptExpansion operation blocked by hook:` / `[& "/private/tmp/.../scripts/check.ps1" -Mode Gate; exit $LASTEXITCODE]: enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` / `Original prompt: /enesi-method:demo` | ✅ `UserPromptExpansion operation blocked by hook:` / `[& "C:\Users\Enesi srl\e2e\enesi-method-plugin/scripts/check.ps1" -Mode Gate; exit $LASTEXITCODE]: enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` / `Original prompt: /enesi-method:demo` |
| 5 | Agent `enesi-method:demo` bloccato | ✅ `PreToolUse:Agent hook error: [& ".../enesi-method-plugin/scripts/check.ps1" -Mode Gate; exit $LASTEXITCODE]: enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` | ✅ Claude ha riportato (percorso omesso nella citazione del modello): `enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` / `  - egm@egm : not installed` / `  - claude-code-setup@claude-plugins-official : not installed`; l'agente non e' partito (nessun `DEMO AGENT RAN`). Riga completa con percorso, dalla prova precedente (stessa VM): `PreToolUse:Agent hook error: [& "C:\Users\Enesi srl\e2e\enesi-method-plugin/scripts/check.ps1" -Mode Gate; exit $LASTEXITCODE]: enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` |
| 6 | Skill di altro plugin passa | ✅ `superpowers:brainstorming` caricata, non bloccata | ✅ stessa cartella e stesso `--plugin-dir` del 3-5: Claude cita la prima riga del contenuto restituito dal tool, `# Brainstorming`, e dice `Nothing from enesi-method blocked it` (SessionStart attivo, quindi il plugin era caricato) |
| 7 | `/enesi-method:check` mai bloccato | ✅ eseguito in `-p` di default (il tool shell ha lanciato `pwsh` senza richieste) con egm vecchio: output `enesi-method requirements are NOT met:` ... `Warning: graphify skill is out of date: run uv tool upgrade graphifyy`, nessun `blocked` | ✅ (gate diretto, non via Claude) `{"hook_event_name":"UserPromptExpansion","command_name":"enesi-method:check"}` e `{"hook_event_name":"PreToolUse","tool_name":"Skill","tool_input":{"skill":"enesi-method:check"}}` con `-Mode Gate`: `exit=0` entrambi. Via Claude, "check non bloccato dal gate" e' osservato SOLO nell'esecuzione con `--allowedTools PowerShell` (output del check ottenuto, nessun `blocked`); senza il flag lo script non parte per il permesso del tool (nota A), quindi li non si distingue dal gate |

Latenza (gate, campioni; `powershell.exe -NoProfile` / `pwsh`, misurata direttamente sullo script):
- Mac, non-method (skill di altro plugin): 3 campioni, 0,27-0,28 s. Mac, method (esegue `claude plugin list`): 1 campione, 1,16 s.
- VM, non-method: 5 campioni, 804-1040 ms (806, 833, 804, 901, 1040). VM, method (percorso con `claude plugin list`): 5 campioni, 1619-1755 ms (1619, 1671, 1755, 1667, 1678).

### Note e differenze dal design
- **A - DA DECIDERE/SISTEMARE PRIMA DEL RILASCIO.** Sulla VM in `-p`, `/enesi-method:check` senza `--allowedTools` non esegue lo script: Claude dice di non esserci riuscito (prima come processo PowerShell annidato, poi come comando diretto "che richiede approvazione") e ripiega sul messaggio di SessionStart. Messaggio esatto del tool PowerShell osservato quando si chiede di lanciare direttamente `& 'C:\Users\Enesi srl\e2e\enesi-method-plugin\scripts\check.ps1' -Mode Check` (senza spawn di `powershell.exe`): `This PowerShell command contains multiple operations. The following part requires approval: & 'C:\Users\Enesi srl\e2e\enesi-method-plugin\scripts\check.ps1' -Mode Check`. Quindi anche la chiamata diretta richiede approvazione in `-p`: evitare il processo annidato NON basta da solo. Con `--allowedTools PowerShell` lo script gira. IPOTESI (non verificata): il primo rifiuto dipende dal `powershell -NoProfile -ExecutionPolicy Bypass -File ...` di `commands/check.md` letto come PowerShell annidato; il testo esatto di quel primo rifiuto non e' stato catturato (parafrasato dal modello). In sessione interattiva l'utente vedrebbe una richiesta di permesso (non provato). Sul Mac il tool shell ha lanciato `pwsh` senza richieste in `-p`.
- Mac: il check segnala anche `Warning: graphify skill is out of date ...` (solo avviso, atteso).
- Percorso nel messaggio di blocco su Windows con slash misti (`C:\Users\Enesi srl\e2e\enesi-method-plugin/scripts/check.ps1`): funziona.
- Rumore preesistente sulla VM (non del plugin): hook SessionEnd bash di `caveman` eseguito da PowerShell -> ParserError su `||` su stderr (gia' in "Residui sulla VM").
- Matcher `^enesi-method:` di `UserPromptExpansion`: verificato funzionante, nessun debug log necessario.
- Pulizia: copie scratch rimosse (Mac e `%USERPROFILE%\e2e`), zip e script messi in `C:\ProgramData\enesiprobe\` rimossi.

## Sonde fase 2a

Data 2026-12-15. Mac: copia di `~/Web/un-progetto-di-prova` (senza `.git`, `node_modules`, `.mcp.json`, `.claude`, `CLAUDE.md`, `AGENTS.md`; `private/vendor` tenuto) nello scratchpad, poi rimossa. Il progetto originale non e' stato toccato. PHP: `$HOME/dunebox/system/bin/php` (8.5). Il `php` in PATH e' quello Homebrew 8.3.36, non adatto (il `vendor` richiede PHP >= 8.5).

### Step 1 - Boost in root (Mac)

La copia non aveva `private/config/boost.php` (solo `private/boost.json` con `guidelines`, `mcp`, `skills`). Creato partendo da quello di campo-dei-fiori, con in `agents.claude_code`:

- `guidelines_path` = `dirname(base_path()).'/CLAUDE.md'`
- `mcp_config_path` = `dirname(base_path()).'/.mcp.json'`
- `skills_path` = `'../.claude/skills'`

Comando: `cd private && ~/dunebox/system/bin/php artisan boost:install -n --guidelines --skills --mcp < /dev/null` (0,5 s, exit 0, tutti e tre i passi "Claude Code.. ✓").

- **Interattivita':** con `-n`/`--no-interaction` non chiede nulla. Opzioni di `boost:install`: `--guidelines`, `--skills`, `--mcp`, piu' le globali di Artisan (`-n`, `--silent`, `-q`, `--env`). Nessuna opzione per scegliere l'agente: usa `private/boost.json` e quelli rilevati.
- **Dove finiscono i file:** `<root>/CLAUDE.md` (inizia con `<laravel-boost-guidelines>`, 7 linee guida), `<root>/.mcp.json`, `<root>/.claude/skills/{infer-conventions,laravel-best-practices,tailwindcss-development,testing-best-practices}`. Niente in `private/.claude`, `private/.ai`.
- **`skills_path` assoluto NON funziona:** con `dirname(base_path()).'/.claude/skills'` Boost lo concatena alla base Laravel e ha creato `private/private/tmp/claude-501/.../2a-probe/.claude/skills/...`. Il percorso va dato RELATIVO a `private/` (`'../.claude/skills'`): cosi' finisce in `<root>/.claude/skills`. (Gli altri due percorsi sono assoluti e funzionano.)
- **`.mcp.json` generato (default):**

```json
{
    "mcpServers": {
        "laravel-boost": {
            "command": "php",
            "args": [
                "artisan",
                "boost:mcp"
            ]
        }
    }
}
```

- **Non funziona cosi' com'e':** `claude -p "..." --model haiku --max-turns 3 < /dev/null` dalla root: `claude mcp list` mostra `laravel-boost: php artisan boost:mcp - ⏸ Pending approval (run `claude` to approve)`; con `--settings '{"enableAllProjectMcpServers":true}'` (solo per la prova) il server risulta `CONNECTION_CLOSED`. Cause osservate: (1) `artisan` e' in `private/`, dalla root `php artisan boost:mcp` da' `Could not open input file: artisan`; (2) il `php` in PATH e' 8.3 e `private/vendor/composer/platform_check.php` rifiuta (`Your Composer dependencies require a PHP version ">= 8.5.0". You are running 8.3.36.`). Anche con il `cd private` ma `php` nudo: `CONNECTION_CLOSED`.
- **Funziona con `.mcp.json` riscritto** (stessa forma di un-progetto-di-prova, php redatto):

```json
{
    "mcpServers": {
        "laravel-boost": {
            "command": "sh",
            "args": ["-c", "cd \"${CLAUDE_PROJECT_DIR:-$PWD}/private\" && exec \"<php>\" artisan boost:mcp"]
        }
    }
}
```

  Con questo, `claude -p ... --settings '{"enableAllProjectMcpServers":true}'` dalla root: "laravel-boost risulta connesso", tool esposti: `browser-logs`, `database-connections`, `database-query`, `database-schema`, `get-absolute-url`, `last-error`, `read-log-entries`, `record-rule`, `search-docs`.
- **Conclusione per il plugin** (superata dalla "Sonda Boost senza cd" più sotto): Boost in root funziona (guidelines e skills nel posto giusto), MA il plugin deve riscrivere la voce `laravel-boost` di `.mcp.json` con `cd private` e il php risolto (percorso della macchina); il default di Boost non parte. In `-p` un server di progetto richiede approvazione (`Pending approval`): in uso normale l'utente la da' una volta.

### Step 2 - Pint con `Invoke-External` (Mac, pwsh)

`Invoke-External '$HOME/dunebox/system/bin/php' @('vendor/bin/pint','--test') '<copia>/private' 120` (percorsi rooted): `Found=True TimedOut=False ExitCode=0`, circa 10,8 s (10764 ms, un campione, primo avvio). Stdout: `{"tool":"pint","result":"passed"}` (il pacchetto `pao` rende JSON), stderr vuoto. `vendor/bin/pint` e' un proxy PHP di Composer con shebang `#!/usr/bin/env php`: lanciandolo con `{php}` si usa il php giusto, non quello del PATH.

### Step 3 - VM Windows (utente "Enesi srl", senza Git/Node/PHP)

Stato prima: `claude.exe` in `C:\Users\Enesi srl\.local\bin\claude.exe`; `git`, `node`, `npm`, `php` assenti (`Get-Command` non li trova). Zip del repo master (`git archive HEAD`, 200 KB) copiato con `utmctl file push` ed espanso in `%USERPROFILE%\mp2a`.

`powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1`:

- Passo 1, marketplace: `Successfully added marketplace: enesi-master (declared in user settings)`. Funziona SENZA Git (sorgente cartella locale).
- Passo 2, plugin: `Successfully installed plugin: master-laravel-enesi-plugin@enesi-master (scope: user)`.
- Passo 3, skill esterne: **FALLISCE** alla prima `npx skills add ...`: `npx : Termine 'npx' non riconosciuto come nome di cmdlet, funzione, programma eseguibile o file script.` (`install.ps1:74`); lo script ha `$ErrorActionPreference = "Stop"` quindi si ferma li' (EXIT=1) e non arriva ai passi seguenti (tra cui `npm i -g agent-browser`).
- Id in `claude plugin list`: `master-laravel-enesi-plugin@enesi-master`, Version 1.4.0, `Read from: C:\Users\Enesi srl\mp2a`, Scope user, `Status: enabled` (installPath `...\.claude\plugins\cache\enesi-master\master-laravel-enesi-plugin\1.4.0`).

Avvio di Pint con l'helper (`lib.ps1` copiato sulla VM, `Invoke-External`, cwd `...\private`, file finti in `vendor\bin`):

- `...\vendor\bin\pint` (file senza estensione, rooted): `Found=False`, `Err=[Eccezione durante la chiamata di "Start" ... "L'eseguibile specificato non è un'applicazione valida per questo sistema operativo."]`. Non lanciabile direttamente.
- `...\vendor\bin\pint.bat` (rooted): `Found=True Exit=0 Out=[bat-ran --test]` (ramo `cmd.exe /c`, ora provato su Windows).
- `php` e `php.exe`: `Found=False` (PHP non installato sulla VM, non installato). `Get-Command php` = False.
- Quindi su Windows: `{php}` + `vendor\bin\pint` come argomento (come sul Mac) oppure `vendor\bin\pint.bat`; mai il file senza estensione da solo. Un PHP assente da' `Found=False` senza errore.

Nota strumenti: `vmexec.sh` restituisce output vuoto se il testo contiene caratteri accentati (messaggi in italiano); aggirato leggendo il file in base64.

### Pulizia
Mac: copia scratch e zip rimossi. VM: `claude plugin uninstall master-laravel-enesi-plugin@enesi-master`, `claude plugin marketplace remove enesi-master`, rimossi `%USERPROFILE%\mp2a`, `pintprobe`, `mp.zip`, `lib.ps1`, `t3.ps1`, `t3out.txt` (restano i file di fase 1 in `C:\ProgramData\enesiprobe`).

### Sonda Boost senza cd (Mac)

Nuova copia scratch (poi rimossa), Boost configurato per la root come sopra (`boost:install -n --guidelines --skills --mcp`, 3 passi ✓). `.mcp.json` riscritto in forma cross-OS, senza `sh -c` ne' `cd`:

```json
{"mcpServers":{"laravel-boost":{"command":"<php>","args":["private/artisan","boost:mcp"]}}}
```

(`<php>` = percorso assoluto del php Dunebox 8.5.) Esito: `claude -p ... --model haiku --max-turns 3 --settings '{"enableAllProjectMcpServers":true}'` dalla root: "laravel-boost risulta connesso", tool elencati `mcp__laravel-boost__browser-logs`, `database-connections`, `database-query`, `database-schema`, `get-absolute-url` (elenco troncato dal `head`). Anche a mano, dalla root: `<php> private/artisan boost:mcp` risponde a `initialize` con `protocolVersion 2025-11-25`. Quindi la forma senza `cd` funziona e sostituisce quella con `sh -c` (Windows incluso, a livello di forma; non provata sulla VM, senza PHP). Resta necessario che il plugin riscriva la voce con il php assoluto e `private/artisan`.

## Verifica end-to-end fase 2a

Data 2026-12-15, plugin `enesi-method` 0.2.0 (commit `4df2f65`). Tutto su COPIE nello scratchpad (`.../scratchpad/2a-e2e/`, senza `.git` e `node_modules`; `private/vendor` tenuto per il Master); nessun progetto in `~/Web` modificato (verificato con `git status` pulito sull'originale del Master). Nessun plugin installato o disinstallato, nessuna impostazione dell'utente toccata.

### Come sono state eseguite le prove (Mac)

- **Flusso (casi a, b, c, d):** `claude -p "/enesi-method:onboarding ..." --plugin-dir <copia del plugin senza hooks/> --model sonnet`, perche' sul Mac dello sviluppatore il gate di fase 1 blocca le skill `enesi-method:*` (EGM non abilitato a livello utente, atteso). Permessi di default: `--permission-mode bypassPermissions`, `acceptEdits` e `--allowedTools` annidati sono stati **negati dal classificatore dell'auto mode** ("Undermining Oversight"), quindi non usati. Le conferme sono state date nel prompt ("rispondi sì a tutte le conferme"): **la modalita' interattiva NON e' stata provata**.
- **Hook (caso e) e gate:** `--plugin-dir` sul plugin **reale** (con `hooks/`), solo per leggere avvisi e blocco.
- Plugin Master 1.4.0 abilitato sul Mac (reale). Dati del plugin in `~/.claude/enesi-method/`: la cartella non esisteva prima; a fine prova ho rimosso `approvati.json`, `locale.json` e la cartella (nessuna voce preesistente da ripristinare).

### Caso (a) Master Laravel, Boost solo in `private/`: OK

Copia di un Master reale (`private/` con Boost gia' in `require-dev`, nessun `.mcp.json`, nessuna config Boost). Run flusso, 1:25 min. Osservato:

- Detect: `master-laravel`, `root_app private`, Laravel 13.42.0, `Boost.Installed true`, `RootConfigured false`.
- `private/config/boost.php` creato con `'claude_code' => ['guidelines_path' => dirname(base_path()).'/CLAUDE.md', 'mcp_config_path' => dirname(base_path()).'/.mcp.json', 'skills_path' => '../.claude/skills']` (relativo, come da design).
- `boost:install -n --guidelines --skills --mcp` eseguito: `CLAUDE.md` e `.claude/skills/` (6 skill) in root.
- `.mcp.json` in root: `{"mcpServers":{"laravel-boost":{"command":"/Users/.../dunebox/system/bin/php","args":["private/artisan","boost:mcp"]}}}`.
- `.gitignore`: aggiunta `.mcp.json`. `locale.json`: `{"tools":{"php":".../dunebox/system/bin/php"}}`.
- Profilo `.enesi/progetto.json` scritto con `-Mode Profile` (test e audit `required: true`); voce in `approvati.json` con impronta `02c28a53...fe8f9e` (sha256 del profilo).
- `claude-automation-recommender` eseguito, raccomandazioni riportate (Pint hook, blocco `vendor/.env`, skill `pre-merge`, context7), non applicate. `CLAUDE.md` di root: linee guida Boost piu' sezione di progetto; quello gia' in `private/` non toccato (duplicati `private/CLAUDE.md`, `private/.mcp.json`, `private/.claude/skills` segnalati come da togliere).
- **laravel-boost connette**: con `--settings '{"enableAllProjectMcpServers":true}'` il primo tentativo da `failed`/`CONNECTION_CLOSED`: causa ambientale, Postgres locale (porta 54422) spento, `artisan` non parte (`SQLSTATE[08006] Connection refused`). A mano con `DB_CONNECTION=sqlite DB_DATABASE=:memory:`, `php private/artisan boost:mcp` dalla root risponde a `initialize` (`protocolVersion 2025-11-25`); sulla sola copia, `.env` portato a sqlite: `{"name":"laravel-boost","status":"connected","source":"project"}` (poi `.env` ripristinato). La forma `command` assoluto + `private/artisan` funziona; in produzione serve il DB del progetto acceso.
- Nota: il flusso, con Postgres spento, ha lanciato `vendor:publish` e `boost:install` con `DB_CONNECTION=sqlite` solo nel comando (scelta del modello, `.env` non toccato). Non sono stati eseguiti test ne' `composer audit`.

### Caso (b) Laravel puro (copia di `un-progetto-laravel`, senza `vendor/`): OK

- Detect: `laravel`, Laravel 12.21.0, `Boost.Installed false`, Candidates `test`, `build`, `audit`; `format: null` con avviso `pint not found: no format check proposed`.
- Boost non installato per scelta del prompt (manca `vendor/`); nessun `.mcp.json`. `CLAUDE.md` creato. Profilo scritto con `-Mode Profile` e approvato (voce in `approvati.json`).
- Da segnalare: il modello ha aggiunto a mano `format` (Pint e' in `require-dev`) al profilo rispetto ai Candidates dello script: consentito dal passo 2 (sviluppatore puo' aggiungere comandi), ma con `vendor/` assente il comando non e' ancora eseguibile.
- Recommender eseguito, non applicato.

### Caso (c) cartella vuota (sito nuovo): OK (parziale per costruzione)

Detect: `Stack other`, `IsNew true`, `HasGit false`, tutti i Candidates `null`. Il flusso propone `master-laravel-enesi-plugin:master-install` nella cartella della sessione (Master Enesi, plugin Master 1.4.0 ok), poi Detect, `git init`, CLAUDE.md, Boost, profilo, recommender. **Non eseguito**; cartella rimasta vuota. In `-p` la domanda "e' un Master?" non puo' ricevere risposta interattiva: la risposta era nel prompt, quindi la formulazione della domanda non e' stata vista.

### Caso (d) clone di un repository gia' onboardato: OK

Copia del risultato di (a) con `.mcp.json` rimosso (percorso nuovo = nessuna voce di approvazione). Strada 1 ("configura questa macchina e riconferma"): Detect `HasProfile true`, `Boost.RootConfigured true`; `.mcp.json` ricreato con la voce `laravel-boost` (php Dunebox assoluto, `private/artisan`); profilo passato **invariato** a `-Mode Profile` -> `Profile written`; md5 di `.enesi/progetto.json` identico prima e dopo (`ee6f8e09...`); nuova voce di approvazione per il nuovo percorso con la **stessa impronta** `02c28a53...` di (a). `CLAUDE.md` e Boost non toccati.

### Caso (e) hook reali (plugin con `hooks/`)

- Copia con `.git` e senza profilo, startup: tra le righe del contesto compare `This project is not onboarded: run /enesi-method:onboarding.` (dopo le righe dei requisiti non soddisfatti: `egm@egm : not enabled` ecc.).
- Gate: `/enesi-method:onboarding` -> `enesi-method blocked enesi-method:onboarding: requirements not met. Run /enesi-method:check for details.` con le righe EGM e i comandi di installazione.
- Progetto con profilo e approvato: nessun avviso di onboarding. Progetto con profilo **ma non approvato** su questa macchina: nessun avviso. E' coerente col README (l'impronta si ricontrolla in fase 2b, non all'avvio): da confermare che sia voluto.
- Ramo del gate "plugin Master disabilitato solo nella copia": non realizzabile senza toccare la config; coperto dai test (`gate.tests.ps1`), non provato qui.

### Windows VM (PowerShell 5.1.26100, utente `Enesi srl`, senza PHP/Git/Node)

Plugin e copia di `un-progetto-laravel` (senza `.git`) copiati con `utmctl file push` in `C:\ProgramData\enesiprobe\e2e`.

- **Suite**: `tests/run.ps1` -> `Passed: 89  Failed: 0`.
- **Detect** (reale, nella copia): stesso risultato del Mac: `Stack laravel`, `LaravelVersion 12.21.0`, `HasGit false`, Candidates `test`/`build`/`audit`, `format null`, avviso `pint not found: no format check proposed`.
- **Profile** (here-string con pipe a `powershell -NoProfile -ExecutionPolicy Bypass -File ...check.ps1 -Mode Profile`): `Profile written: ...\proj\.enesi\progetto.json`, exit 0; `.enesi\progetto.json` creato; `approvati.json` con la chiave `C:\\ProgramData\\enesiprobe\\e2e\\proj` e impronta sha256. Profilo con `cmd` stringa invece di array: `enesi-method profile failed: invalid profile: verify.audit : cmd must be a non-empty array of strings`, exit 1. Nota: un profilo con una chiave extra (`"x": 1`) e' accettato (nessuna validazione di chiavi sconosciute).
- **Avviso all'avvio con Claude reale** (`claude --plugin-dir <copia> -p "Hai avvisi enesi-method nel contesto? Citali"`, haiku, in una cartella con `.git` e senza profilo): Claude cita sia i requisiti mancanti (`egm@egm`, `claude-code-setup@claude-plugins-official`, con i comandi di installazione) sia `Progetto non onboardato ... /enesi-method:onboarding`. L'avviso arriva su Windows.
- Pulizia VM: rimossi `e2e`, gli zip e gli script; `approvati.json` dell'utente VM rimosso (non era stato salvato prima: dall'ultima fase potevano esserci voci di prove precedenti, non verificabile).

### Tabella

| Controllo | Mac | VM Windows |
|---|---|---|
| Suite di test | non rieseguita qui (fase 1/2a) | 89 PASS |
| Detect (Laravel puro) | OK (b) | OK, identico al Mac |
| Detect (Master) | OK (a) | non provato (nessun Master sulla VM) |
| Detect (cartella vuota) | OK (c) | non provato |
| Profile + approvazione | OK (a, b, d) | OK, invalido -> exit 1 |
| Boost in root + `.mcp.json` | OK (connette con DB acceso; prova con sqlite) | non provato (no PHP) |
| Avviso all'avvio | OK (e) | OK |
| Gate | blocca (EGM non abilitato, atteso) | non provato su VM |
| Interattivo / risposte alle conferme | non provato (`-p`) | non provato |

### Differenze dal design / da segnalare

1. L'avviso all'avvio compare solo senza profilo: un profilo presente ma non approvato su quella macchina non avvisa fino alla fase 2b.
2. `-Mode Profile` non rifiuta chiavi sconosciute nel profilo.
3. Con Postgres spento sul Master, `boost:install` e `laravel-boost` non partono: per il collega serve il DB del progetto acceso (o l'onboarding lo deve annotare nel riepilogo).
4. Sul Master l'onboarding lascia duplicati in `private/` (`CLAUDE.md`, `.mcp.json`, `.claude/skills`) quando Boost era gia' configurato li'; li segnala ma non li rimuove.
5. `claude -p` annidato con flag di permessi larghi e' negato dall'auto mode: le prove di flusso usano i permessi di default.

## Sonde fase 2b

Sonde eseguite su Mac (Darwin, pwsh, git 2.56.1, Claude Code 2.1.327) in cartelle usa-e-getta dello scratchpad. Nessun server Deck chiamato; nessun file del plugin modificato.

### Step 1 (Windows): stdin e kill dell'albero

VM Win11 ARM64, PowerShell 5.1.26100, eseguito come SYSTEM tramite guest agent (l'utente non era loggato; la prova non dipende dall'utente). `stdin.cmd` (`echo started`, `set /p X=`, `echo got`) e `tree.cmd` (`echo started`, `ping -n 61 127.0.0.1 >nul`, `echo done`), lanciati con `Invoke-External` attuale (ramo `cmd.exe /c`, timeout 5 s) e con una variante con stdin chiuso + `taskkill`.

| Prova | Esito |
|---|---|
| A: `Invoke-External` attuale, `stdin.cmd` | non resta appeso (`started got`, 0 s): qui lo stdin ereditato dal guest agent è già chiuso. Sotto Claude Code lo stdin può essere una pipe aperta (sul Mac resta appeso): la chiusura esplicita resta necessaria |
| B: `Invoke-External` attuale, `tree.cmd` | timeout dopo 5 s, `Stdout` vuoto (output parziale perso), **`PING` resta vivo** dopo `$p.Kill()` |
| C: stdin chiuso (`RedirectStandardInput` + `StandardInput.Close()` dopo `Start()`), `stdin.cmd` | esce subito, `started got` |
| D: stdin chiuso + `taskkill.exe /T /F /PID <pid>` al timeout, `tree.cmd` | `taskkill` termina `cmd.exe`, `PING` e il conhost; EOF delle pipe entro 2 s; output parziale `started` recuperato; **nessun `PING` vivo** |

Implicazioni per il Task 2: su Windows `taskkill /T /F /PID` (messaggi localizzati: non analizzarne il testo, solo l'esito), poi attesa limitata dell'EOF e restituzione dell'output già letto; il ramo `cmd.exe /c` funziona (rimuovere il commento "untested").

### Step 2 (Mac): stdin e kill dell'albero

Script `readstdin.sh` (`cat >/dev/null; echo done-stdin`) e `child.sh` (stampa `started`, avvia `sleep 60 &`, stampa `partial-out`, `wait`), lanciati con `Invoke-External` attuale (`pwsh -NoProfile -File t.ps1`, timeout 4 s).

- **(a) stdin**: `Invoke-External` attuale NON chiude stdin: `readstdin.sh` resta appeso fino al timeout (`TimedOut=True Exit=-1`, 4 s). Con `RedirectStandardInput=$true` + `$p.StandardInput.Close()` termina subito (`exited=True out=done-stdin`).
- **(b) nipote dopo il kill**: dopo il timeout `$p.Kill()` termina solo il figlio; il `sleep 60` resta vivo, riparentato a PID 1 (`ps`: `19480 1 19470 sleep 60`). Inoltre con il timeout `Stdout` torna vuoto (`stdout=[]`), l'output parziale viene perso.
- **Gruppo di processi**: il figlio avviato da .NET `Process.Start` ha lo STESSO pgid di pwsh (`pwsh pid=19505 pgid=19503`, figlio e nipote pgid=19503). `kill -TERM -<pgid>` ucciderebbe anche pwsh: NON usabile (macOS non ha `setsid`).
- **Metodo che funziona**: raccogliere i discendenti PRIMA di uccidere il padre, con `pgrep -P <pid>` ricorsivo, poi `kill -TERM <discendenti>` e `$p.Kill()`:
  `function Get-Desc($id){ foreach($c in @(pgrep -P $id)){ if($c){ $c; Get-Desc $c } } }`. Risultato: `sleep` terminato (`Terminated: 15`), nessun processo vivo dopo.
- **Output parziale**: con `ReadToEndAsync()` avviato prima e kill dell'albero, il task arriva a EOF entro 2 s e `Result` contiene `started|partial-out`. Uccidendo solo il padre, il nipote terrebbe aperta la pipe: l'EOF non arriva (per questo oggi c'e' il `WaitAll(...,2000)`).
- **Implicazioni Task 2**: su Mac/Linux kill = `pgrep -P` ricorsivo prima di `Kill()` (fallback `ps -o pid=,ppid=`); chiudere stdin subito dopo `Start()`; al timeout leggere `.Result` dei task gia' completati dopo il kill dell'albero (breve attesa, es. 2 s). Su Windows il metodo (`taskkill /T /F`) resta da provare (Step 1).

### Step 3 (Mac): `git rev-list` e quotepath

Repo in scratchpad con remote bare locale (`GIT_CONFIG_GLOBAL=/dev/null`). Comando: `git rev-list HEAD --not --remotes --oneline`.

| Caso | Esito osservato |
|---|---|
| Branch `feat` nuovo mai pushato, 2 commit (f1,f2) | `f2`, `f1`: solo i commit propri (main e' gia' sul remote) |
| `main` avanza sul remote (m1, pushato) e viene mergiato in `feat` + commit f3 | `f3`, `merge main`, `f2`, `f1`: m1 NON compare; compare il commit di merge stesso (con `--no-merges` sparirebbe) |
| Remote avanza (m2) ma senza `git fetch`: `remotes/origin/main` vecchio | m2 compare tra i commit "propri" (falso positivo); dopo `git fetch` sparisce. Quindi il fetch e' necessario (warning `git fetch failed: working with local state` coerente) |
| Branch gia' pushato con un commit locale in piu' | solo `f4` |
| Repo SENZA remote | exit 0 e TUTTA la storia (`c2`, `c1`): non e' un errore, quindi senza remote serve la base esplicita (`no remote: base required`) |
| Base esplicita: `git rev-list --oneline HEAD --not HEAD~1` | `c2` (equivale a `HEAD~1..HEAD`) |

Quotepath (file `è file.txt`, `日本.txt`):

- Default: `"\303\250 file.txt"` e `"\346\227\245\346\234\254.txt"` (virgolettati, ottali).
- `git -c core.quotepath=off diff --name-only HEAD~1`: `è file.txt`, `日本.txt` (UTF-8 reale, spazio incluso senza virgolette).
- `-z` con quotepath off: percorsi separati da `\0`, UTF-8 intatto: la forma piu' robusta (nomi con a-capo o virgolette).
- `git merge-base HEAD origin/main` funziona come base del diff.
- Implicazione Task 3: usare `--not --remotes` dopo un fetch; con 0 remote richiedere `-Base`; `-c core.quotepath=off` (meglio `-z`) per i nomi; decidere se escludere i merge (`--no-merges`). Su Windows ricordare l'encoding di stdout (UTF-8) in `Invoke-External`.

### Step 4 (Mac): `${CLAUDE_PLUGIN_ROOT}` in agenti e command, shell in background

Plugin usa-e-getta `probe2` (`.claude-plugin/plugin.json`, `agents/echoer.md`, `commands/showroot.md`, entrambi con il testo `[${CLAUDE_PLUGIN_ROOT}]` nel corpo), lanciato con `claude --plugin-dir <plugin> --model haiku -p ... < stdin`.

- **Command**: `/probe2:showroot` risponde `ROOT=[/private/tmp/.../scratchpad/pl]`: `${CLAUDE_PLUGIN_ROOT}` SOSTITUITA nel corpo del command.
- **Agente**: lanciato con Agent tool `subagent_type probe2:echoer`: risponde `ROOT=/private/tmp/.../scratchpad/pl` (percorso reale): SOSTITUITA anche nel corpo dell'agente (agents/*.md). (Il modello ha tolto le parentesi quadre ma il percorso e' risolto, quindi non e' il testo letterale.)
- Nota: con `-p` senza stdin chiuso compare `Warning: no stdin data received in 3s`: usare `< /dev/null`.
- **Implicazione Task 7**: nel `commands/consegna.md` si puo' usare `${CLAUDE_PLUGIN_ROOT}` direttamente (come negli altri command).
- **Comando oltre 10 minuti in background**: NON misurato (impraticabile in questa sonda). Da documentazione (https://code.claude.com/docs/en/tools-reference.md, sezioni "Time limit for background commands" e `BASH_MAX_TIMEOUT_MS` in env-vars.md): il foreground ha tetto 10 min (default 2 min; `BASH_MAX_TIMEOUT_MS` default 600000). In sessione locale da terminale/desktop/VS Code i comandi in background NON hanno limite; in sessioni non presidiate (`-p`, SDK, CI, cloud) il limite e' 30 min (10 min in `-p` con prompt come testo), o il `timeout` passato con `run_in_background` fino a 2 h. Alla scadenza il comando e' fermato con avviso `Background command "<description>" was stopped after reaching its background time limit`. Limite introdotto da v2.1.285 (dalla v2.1.288 non si applica alle sessioni locali interattive). Implicazione Task 7: un `-Mode Verify` con `timeout` > 540 s va in background (come da piano); in sessione interattiva non ha limite, in `-p` conviene passare `timeout` esplicito.

### Step 5: API Deck (solo da documentazione, https://deck.readthedocs.io/en/latest/API/)

Nessuna chiamata effettuata. Intestazioni per tutte le richieste: `OCS-APIRequest: true`, `Content-Type: application/json`, auth basic (`utente:password-app`), `Accept: application/json` negli esempi.

- **Commentare una card**: `POST /ocs/v2.php/apps/deck/api/v1.0/cards/{cardId}/comments` (endpoint OCS, NON sotto `/index.php/apps/deck/api/v1.0`), corpo `{"message":"...","parentId":null}`; `message` max 1000 caratteri (limite da rispettare nel riassunto); le menzioni (`@utente`) sono interpretate dal server. Risposta in `ocs.data`. Altri: `GET` lista (`limit` 20, `offset`), `PUT .../comments/{commentId}` (solo l'autore).
- **Spostare una card in un'altra colonna (stack)**: `PUT /index.php/apps/deck/api/v1.0/boards/{boardId}/stacks/{stackId}/cards/{cardId}/reorder` con corpo `{"order": <posizione>, "stackId": <stack di destinazione>}`; `stackId` e `boardId` nel percorso sono quelli di origine; risposta 200. `PUT .../cards/{cardId}` (update) accetta solo title, description, type, order, duedate: non cambia lo stack.
- **Trovare gli id**: `GET /index.php/apps/deck/api/v1.0/boards/{boardId}/stacks` (stack con le card), `GET .../stacks/{stackId}/cards/{cardId}` (dettaglio card, dice in quale stack/board sta); l'id card e' quello del link card.
- Base REST: `https://<host>/index.php/apps/deck/api/v1.0`; base OCS (commenti, config): `https://<host>/ocs/v2.php/apps/deck/api/v1.0/`.
- Da verificare al primo uso reale: base64 di `utente:password-app`, il nome dello stack "delivered" va cercato con `GET /boards/{boardId}/stacks` (la doc non fissa un nome), e quale boardId serva per card spostate tra board diversi (la doc non lo copre: stesso board).

### Regole PowerShell del command consegna (VM, 2026-12-16)
Claude Code reale come utente `Enesi srl` (`claude -p --plugin-dir <copia> --permission-mode default`), command di prova con lo stesso `allowed-tools` di `consegna.md`; provato con cartella del progetto **e** cartella del plugin con spazi nel percorso. Esito identico nei due casi:
- **eseguite senza richiesta**: `& "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Delivery`, `-Mode Cleanup`, `-Mode Verify -Check test|format|static|build|audit`, `git status --porcelain` (8 su 8; esiti dello script coerenti: senza profilo Delivery `Ok=false`, Verify `invalid` exit 3, Cleanup exit 0);
- **richiesta di approvazione**: `'...' | & ... -Mode Profile` ("pipeline expression source that cannot be statically validated"), `& ... -Mode Deck -Card 1 -ToStack x`, `& ... -Mode Delivery; Write-Output X`.

### Sonde fase 2c

#### EGM `artifact directory` (Mac, 2026-12-16)
Copia di `~/.claude/plugins/cache/egm/egm/0.2.0` nello scratchpad, caricata solo con `--plugin-dir <copia> --add-dir <copia>` (senza `--add-dir` haiku non riesce a leggere `docs/claude.md` del plugin: permesso negato in `-p`). Progetto finto con `git init`, un commit con `CLAUDE.md` (`EGM artifact directory: .enesi/tmp/egm`) e `.enesi/tmp/.gitignore` = `*`. Comandi: `claude -p --plugin-dir <copia> --add-dir <copia> --permission-mode acceptEdits --model haiku "/egm:egm-lite aggiungi una funzione somma in somma.php ..."`, poi `claude -p -c ... "checklist"`. egm-lite fa una fase per turno: nel primo turno propone e chiede conferma, nel secondo scrive `egm_lite_checklist.md`.

- **La riga in `CLAUDE.md` di progetto, in questo ambiente di sonda, NON viene caricata**: un `claude -p --model haiku` lanciato nella cartella (senza plugin) dice di non avere nel contesto nessun `CLAUDE.md` di progetto, nemmeno con un `CLAUDE.md` che dice "la parola segreta è KIWI" e con `--setting-sources user,project,local`. Succede perché la sonda gira come sessione figlia di un'altra sessione Claude Code (`CLAUDE_CODE_CHILD_SESSION=1`, `CLAUDECODE=1`), cartella sotto `/private/tmp`; non è stato chiarito quale dei due fattori sia la causa (togliere le due variabili non ha cambiato l'esito). Di conseguenza con la sola riga in `CLAUDE.md` il file è finito nella radice del progetto (`./egm_lite_checklist.md`, `git status --porcelain` = `?? egm_lite_checklist.md`), ma questo NON prova che EGM ignori la riga: il modello non l'ha mai vista. Nessun `[State Advisory]` né permesso negato sulla scrittura (la `Write` è riuscita); `docs/claude.md` è stato letto (confermato con `--output-format stream-json`).
- **Con la stessa riga nel prompt** (altra fonte documentata in `docs/claude.md`: "If the user's prompt or agent instructions file has a line `EGM artifact directory: <path>`"), dopo aver rimosso il file precedente: `claude -p ... "/egm:egm-lite aggiungi una funzione somma in somma.php (file nuovo nella radice). EGM artifact directory: .enesi/tmp/egm"` e `claude -p -c ... "checklist"`. Esito: il file è in `.enesi/tmp/egm/egm_lite_checklist.md` (cartella creata da EGM, 644, 1,8K), nessun `egm_lite_checklist.md` nella radice, `git status --porcelain` **vuoto**. Quindi EGM rispetta la riga, e `.enesi/tmp/.gitignore` = `*` copre la sottocartella `egm`.
- **Non provato**: il caricamento della riga da `CLAUDE.md` in una sessione Claude Code normale (non figlia). Resta da confermare a mano, una volta, in un progetto vero.
- Intestazione del checklist generato: `# Checklist: ...`, `**Richiesta:**`, `**Baseline di revisione:**`, `## Target di modifica` con `- [ ]`. La riga `**Spec Review Status:**` non compare finché non c'è una revisione Goldfish (non lanciata). Formato dal `SKILL.md` di egm-lite (righe 160 e 381): `**Spec Review Status:** Verified [✅ LGTM]`, rimossa quando i task cambiano.
- Testo di chiusura di `egm-review-loop` (`SKILL.md`, Step 3, invocazione manuale): *"The review loop has completed after [N] rounds ([converged | accepted at cap | halted]). Open findings are in the report. Would you like to proceed to the next stage, or do you have any final questions?"* (se è un sotto-flusso di `egm-review` esce senza testo e restituisce il controllo al flusso padre).

#### Verifica del controller (2026-12-16)
- Il `CLAUDE.md` del progetto **viene caricato** in `claude -p` (prova "parola segreta" con esito corretto sia nello scratchpad sia sotto la home): il dubbio del primo giro non regge.
- Riga `EGM artifact directory: .enesi/tmp/egm` **solo nel `CLAUDE.md`**: `/egm:egm-lite` + `checklist` con haiku e con sonnet scrivono `egm_lite_checklist.md` nella **root** (`git status`: `?? egm_lite_checklist.md`). EGM non applica da solo la riga del `CLAUDE.md`.
- Stessa riga **nel testo del command** (`/egm:egm-lite <richiesta>. EGM artifact directory: .enesi/tmp/egm`), sonnet: checklist in `.enesi/tmp/egm/`, `git status` vuoto.
- Conseguenza per `progetta`: i command EGM proposti allo sviluppatore portano in coda la riga; la riga nel `CLAUDE.md` resta (utile se una versione futura di EGM la legge); `progetta` cerca comunque i file EGM noti nella root e propone di spostarli in `.enesi/tmp/egm/`.

#### Prova del Task 6 (Mac, 2026-12-16)
- **Step 2 (`claude -p --plugin-dir ... /enesi-method:progetta`): rimandato**, gate non a norma sul Mac (copia EGM 0.1.1 locale rimasta in un altro progetto). Non installato né disinstallato nulla, configurazione reale intatta.
- **Step 3**, tutto nello scratchpad: `CLAUDE_CONFIG_DIR` su una home finta, repo `main` con remote bare locale (push di `main`), profilo scritto con `Write-EnesiProfile` e approvato con `Save-ProfileApproval` (schema 1, stack `laravel`, `root_app` `.`, `verify.test = { cmd = ['echo','ok'], cwd = '.', required = true }`, tracker `jira` `ref = 'PROJ'`). Nota: il validatore richiede `required` booleano e `cwd` relativo se l'oggetto `verify.test` ha quei campi; senza `cwd` valido il profilo è rifiutato.
- Branch `feat` con `docs/piani/2026-12-16-somma.md` (`Ticket: PROJ-7`, `Taglia: piccolo`, `Data: 2026-12-16`) e commit di codice `PROJ-7 somma`. `pwsh -NoProfile -File enesi-method-plugin/scripts/check.ps1 -Mode Delivery` dalla root: `Ok: true`, `Problems: []`, `Warnings: []`, `Tickets: ["PROJ-7"]`, `Plans: ["docs/piani/2026-12-16-somma.md"]`, `Counts` Commits 1 / Files 2 / Diffs 2, `Subjects: ["PROJ-7 somma"]`, `DiffDir` sotto `.enesi/tmp/enesi-consegna-*`, file scritti `commits.txt`, `files.txt`, `skipped.txt`, `mappa.txt`.
- Variante senza piano (piano rimosso con un commit `PROJ-7 senza piano`): `Ok: true`, `Plans: []`, `Warnings: ["no plan found"]`, `Tickets` ancora `["PROJ-7"]`.
- `-Mode Cleanup`: `Cleanup done: 2 removed` (le due cartelle `enesi-consegna-*`).

#### Prova di `/enesi-method:progetta` con Claude reale (Mac, 2026-12-16)
Dopo la rimozione della copia EGM 0.1.1 il gate passa (`requirements: OK`). Progetto finto nello scratchpad (git, profilo `other` con `verify.test`, senza tracker, profilo **non** approvato), plugin con `--plugin-dir`, EGM 0.2.0 dall'installazione utente, sonnet, turni concatenati con `-c`.
- Primo avvio: segnala il profilo non approvato e rimanda all'onboarding, propone (senza scrivere) riga nel `CLAUDE.md`, `.enesi/tmp/.gitignore` e `.enesi/tmp/egm/`, salta il ticket (nessun tracker), propone taglia piccolo e il command `/egm:egm-lite <richiesta>. EGM artifact directory: .enesi/tmp/egm`, dice di fermarsi prima di `exec`.
- Dopo il sì: scritture fatte. `egm-lite` + `checklist` + tre giri `goldfish` → `.enesi/tmp/egm/egm_lite_checklist.md` con `**Spec Review Status:** Verified [✅ LGTM]`; EGM stesso ricorda di non usare `exec` nel flusso `progetta`.
- Rilancio in **sessione nuova**: riconosce lavoro in corso e checklist approvata, chiede di confermare ripresa e taglia, mostra il piano breve (Obiettivo, File toccati, Come si verifica) con le tre righe d'intestazione prima di salvarlo; dopo il sì scrive `docs/piani/2026-12-16-somma-php.md`, non committa, ricorda il commit e la consegna. `git status`: solo `CLAUDE.md` modificato e `docs/` nuovo.
- Attrito: i controlli di sola lettura del passo 0 (`ls`, `test -L`) passano dallo strumento Bash e chiedono approvazione; in `claude -p` senza permessi il command si ferma e lo spiega (comportamento corretto). In sessione interattiva lo sviluppatore approva.

#### `-Mode Design` pre-approvato (2026-12-16)
Il passo 0 di `progetta` ora legge lo stato con una sola chiamata di sola lettura (`-Mode Design`), pre-approvata nel command.
- Mac, Claude reale (sonnet, `claude -p` senza permessi extra): il rilancio di `progetta` sul progetto di prova legge lo stato senza richieste, riconosce il piano già salvato e propone solo di svuotare `.enesi/tmp/egm/`.
- VM Windows, Claude reale come utente "Enesi srl", command di prova con lo stesso `allowed-tools` di `progetta.md`, progetto con spazi nel percorso: `& "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Design` eseguito senza richiesta (JSON corretto, piano trovato con `Ticket: nessuno`); `-Mode Design -Dir x` e `-Mode Deck ...` chiedono l'approvazione.
- Suite: Mac 196, VM PS 5.1 + git 195.

### Prova e2e di `/enesi-method:consegna` con il plugin caricato (Mac, 2026-12-16)
Claude reale (sonnet), plugin da `--plugin-dir`, requisiti a norma a livello utente, progetto di prova con remote locale, un commit con piano in `docs/piani/`, profilo approvato (voce temporanea in `~/.claude/enesi-method/approvati.json`, file rimosso a fine prova; prima non esisteva), `--permission-mode acceptEdits`, `stream-json` per vedere comandi e rifiuti.
- Primo giro: fermo al controllo del working tree. **RTK** (hook PreToolUse `rtk hook claude`) riscrive `git status --porcelain` in `rtk git status --porcelain`, che non corrisponde a `Bash(git status *)`. Inoltre Claude accodava `; echo "exit=$?"` e un ciclo `for` alle chiamate dello script: rifiutate.
- Secondo giro (dopo `-Mode Status`): il revisore non legge gli allegati in `${CLAUDE_PLUGIN_ROOT}/references/` (fuori dal progetto); il revisore lanciato in background fa riprendere il command in un turno successivo, dove `-Mode Cleanup` non è più pre-approvato.
- Correzioni (0576bec, 0709309): `-Mode Status` fa da sé `git status --porcelain` (exit 0 pulito, 1 modifiche elencate, 3 errore); regola esplicita "nessun comando accodato"; `Write-DeliveryFiles` copia gli allegati in `<DiffDir>/references/`; revisori in primo piano.
- Terzo giro: **nessun rifiuto**. Delivery, Verify (5 controlli), Status, `verifica.txt`, revisore (legge commit, diff, piano, allegati copiati), Cleanup, riepilogo con "puoi fare il push".
- VM Windows (Claude reale, utente "Enesi srl", cartella con spazi): `& "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Status` eseguito senza richiesta (exit 1, `changes: ?? a.txt`); con `-Dir x` chiede approvazione. Suite: Mac 209, VM 207 (PS 5.1 + git).

### Prova e2e di `/enesi-method:consegna` su Windows (VM, 2026-12-16)
Requisiti installati sulla VM con i comandi mostrati da `-Mode Check` (marketplace EGM, `egm@egm`, `claude-code-setup@claude-plugins-official`; Graphify c'era già): `requirements: OK`. Progetto di prova in `C:\ProgramData\enesiprobe\w2e\proj con spazi` (remote bare locale, commit con piano, profilo approvato nella home dell'utente della VM), Claude reale come "Enesi srl", `--permission-mode acceptEdits`.
- Strumento PowerShell con `& "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" ...`: Delivery, Verify (`test`), Status, `verifica.txt`, revisore in primo piano (commit, diff, piano, `references/` copiati), Cleanup. **Nessun rifiuto.**
- Esito del revisore coerente: "da correggere" (il controllo `test` del profilo di prova, `git --version`, non esercita la funzione), piano giudicato aderente, "puoi fare il push" negato con la via della forzatura motivata.

### Prova di Deck su un server reale (Nextcloud aziendale, board di prova 7, 2026-12-16)
Credenziali salvate dallo sviluppatore con `-Mode Secret` nel suo terminale (file 600, mai letto da Claude; file e approvazione temporanea rimossi a fine prova). Colonne: 17 "To do", 18 "Doing", 19 "Done"; card 35.
- `-Mode Secret` lanciato nel terminale senza input sembrava "non fare nulla" (aspettava il JSON su stdin in silenzio): ora chiede utente e password per le app (nascosta) se l'input non è rediretto (1554e4f; su Mac `PtrToStringBSTR`, non `PtrToStringAuto`).
- `-Mode Deck -ToStack Doing` falliva con "stack not found": in PowerShell 7 `Invoke-RestMethod` restituisce l'array JSON delle colonne come un unico oggetto. Corretto appiattendo la risposta, con test (7791ce4). Poi: "Card 35 moved to Doing".
- Consegna con Claude reale (commit con il link della card, piano con `Ticket:` = link): verifica, revisione approvabile, ticket `#35` rilevato, commento proposto con conferma. Dopo "sì" (chiamate Deck approvate per la prova): commento scritto in un file sotto `.enesi/tmp/enesi-consegna-commento/`, pubblicato, card spostata in "Done", pulizia. Nessun rifiuto. Nota: la cartella della consegna era già stata pulita al primo turno (che si chiude con la domanda), Claude ne ha creata una nuova con il nome ammesso.
- **Correzione dopo la verifica sulla board** (la card risultava ferma in "To do", con il commento presente e "Modified" aggiornato): il server rispondeva 200 a `reorder` ma riordinava la card nella sua colonna. Lo `{stackId}` del percorso prevale sul corpo della richiesta: va messa la colonna **di destinazione** (la documentazione la descrive come colonna attuale). Con la correzione: card 35 spostata in "Doing" (confermato sulla board) e poi in "Done".

## 0.6.0: progettazione leggera e modelli (Mac, 2026-12-17)

Copie in scratchpad (un progetto Master reale senza `vendor`, `node_modules`, `.git`; cartella vuota per i modelli), `claude -p ... --plugin-dir <branch>`; nessun progetto in `~/Web` modificato.

- **Piccolo** (auto mode, sonnet): 13 turni, 1,5 min, un `enesi-method:revisore-piano` in primo piano (`run_in_background: false`), un giro, piano salvato in `private/docs/piani/` con le tre righe di intestazione. Prima, su un progetto Master reale, la progettazione EGM era durata ~130 min (100 nel review-loop, 5 giri).
- **Medio** (`--permission-mode default`): con `Write(...)` in `allowed-tools` la scrittura di `piano_bozza.md` è negata; `Edit(.enesi/tmp/egm/**)` la pre-approva (provati anche `Write(/...)`: negato; `Edit(/.enesi/tmp/egm/**)`: ok). Con la regola nel command: 20 turni, 2,5 min, 0 permission denials (lettura del codice con Read/Grep/Glob; l'Explore integrato usa Bash, negato in default).
- **Ripresa** in sessione nuova con solo `piano_bozza.md`: riconosce il percorso leggero, riparte dalla revisione (3b.4), nessun comando EGM proposto.
- **Modelli**: `/enesi-method:modelli` su `settings.local.json` con `permissions` ed `env.FOO`: chiavi conservate, aggiunte `model`, `advisorModel`, `env.CLAUDE_CODE_SUBAGENT_MODEL`; `Explore.md` escluso via `info/exclude`. Sessione successiva (modelli dai transcript): principale `claude-opus-5-5`, general-purpose `claude-sonnet-5-5`, Explore (locale, `isBuiltIn: false`) `claude-haiku-5-5`, `revisore-piano` (`model: inherit`) `claude-opus-5-5`. Advisor Fable non verificato.
- **Windows** (VM, PS 5.1, Claude Code dell'utente "Enesi srl", `--plugin-dir` copia del branch, `--permission-mode default`, sonnet): suite Passed 221 Failed 0 (il test del link sulla bozza non gira senza permesso di creare symlink); `/enesi-method:progetta` piccolo: 9 turni, 0 permission denials, 1 `revisore-piano` in primo piano, bozza scritta in `.enesi/tmp/egm/` (la regola `Edit(.enesi/tmp/egm/**)` vale anche lì).
- **Non provato**: sessione interattiva.
- Suite: Passed 222, Failed 0.

## 0.7.0: Graphify nell'onboarding (Mac, 2026-12-17)

Copia di un progetto Master reale (senza `vendor`, `node_modules`, `.git`; repository git nuovo e pulito), `claude -p ... --plugin-dir <branch>`.
- Solo il passo 9 dell'onboarding: 8 turni, 0 permission denials. `graphify update .` in pochi secondi (2243 nodi, AST, nessun costo); sezione `## graphify` nel `CLAUDE.md`; i tre hook `hook-guard` spostati in `.claude/settings.local.json` (con il percorso assoluto dell'eseguibile) e `settings.json` creato da graphify cancellato; git hook installati; `.gitattributes` creato da `graphify hook install` cancellato. `git status --short`: solo `.gitignore` e `CLAUDE.md`.
- `/enesi-method:progetta` medio con il grafo e gli hook di graphify, `--permission-mode default`: prima prova 22 turni con il `cd "${CLAUDE_PROJECT_DIR:-$PWD}"` di Claude negato (la regola pre-approvata non vale con le variabili) e letture via shell negate; dopo la correzione del testo (percorso per intero, `graphify query/explain/path` pre-approvati su Mac) 18 turni, negati solo due `ls` riscritti da RTK in `rtk ls`. Gli hook di graphify aggiungono solo contesto (suggeriscono `graphify query`), non bloccano.
- Suite: Passed 222, Failed 0.

## 0.7.1: passo 10 su Mac, Graphify su Windows (2026-12-17)

- **Passo 10 (Claude Code Setup), Mac**, copia di un progetto Master: 10 turni, 0 denials; proposte mostrate a parte, le due scelte applicate in `.claude/settings.json` (blocco di `.env`/`composer.lock`, Pint sui PHP), JSON valido. Problema: gli hook usavano `sh` e `jq`, che sui PC Windows di solito mancano: aggiunta la regola di portabilità (0.7.1).
- **Passo 9 (Graphify), Windows** (VM, utente "Enesi srl", Claude Code reale, `--plugin-dir`): con `--allowedTools Bash PowerShell` (in interattivo sono conferme) 0 denials. Claude ha usato Git Bash. Hook in `.claude/settings.local.json` con il percorso tra virgolette (`"C:/Users/Enesi srl/.local/bin/graphify.EXE" hook-guard ...`); `settings.json` cancellato; `.gitattributes` cancellato; git hook installati; `git status --short` (come utente): solo `.gitignore` e `CLAUDE.md` (`settings.local.json` ignorato dal global ignore dell'utente). Sessione nuova: l'hook su Read scatta e aggiunge il contesto di graphify. Commit di prova: il post-commit ricostruisce il grafo in background (nuova funzione presente in `graph.json` dopo ~25 s); PowerShell mostra il messaggio dell'hook su stderr come `NativeCommandError`, innocuo.
