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

Plugin caricato con `claude --plugin-dir <copia scratch>` (copia con `skills/demo`, `commands/demo.md`, `agents/demo.md` usa-e-getta, non committati), `-p ... --model haiku --max-turns 3`. Mac: Claude Code 2.1.327, da `Web/passaporto-prodotto` (egm 0.1.1, non a norma). VM: Claude Code 2.1.347, da `%USERPROFILE%\enesi-probe\work` (stessa cartella per tutti i controlli; superpowers attivo li; egm e claude-code-setup non installati). Test suite sulla VM (`tests\run.ps1`): **Passed: 44 Failed: 0**.

Limite generale: tutti i controlli sono stati eseguiti in modalita `-p` (non interattiva); la TUI interattiva NON e' stata provata.

| # | Controllo | Mac | VM |
|---|---|---|---|
| 1 | `/enesi-method:check` mostra il blocco e il comando | ✅ `enesi-method requirements are NOT met:` / `  - egm@egm : version 0.1.1 is below 0.2.0 (scope local, path /Users/emanueletoffolon/Contenuti/emanuele); remove it with: cd "/Users/emanueletoffolon/Contenuti/emanuele"; claude plugin uninstall egm@egm --scope local` | ⚠️ in `-p` lo script NON viene eseguito di default: serve `--allowedTools PowerShell` (nota A). Con il flag: `enesi-method requirements are NOT met:` / `  - egm@egm : not installed` / `  - claude-code-setup@claude-plugins-official : not installed` + comandi di install + consigliati (rtk) |
| 2 | Avviso SessionStart arriva a Claude | ✅ `SessionStart:startup hook success: enesi-method requirements are NOT met:` / `  - egm@egm : version 0.1.1 is below 0.2.0 (scope local, path /Users/emanueletoffolon/Contenuti/emanuele); remove it with: ...` | ✅ `SessionStart:startup hook success: enesi-method requirements are NOT met:` / `  - egm@egm : not installed` / `  - claude-code-setup@claude-plugins-official : not installed` |
| 3 | Skill `enesi-method:demo` bloccata col motivo | ✅ `PreToolUse:Skill hook error: [& ".../scripts/check.ps1" -Mode Gate; exit $LASTEXITCODE]: enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` | ✅ `PreToolUse:Skill hook error: [& "C:\Users\Enesi srl\e2e\enesi-method-plugin/scripts/check.ps1" -Mode Gate; exit $LASTEXITCODE]: enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` poi `  - egm@egm : not installed` ecc. e `This hook comes from the enesi-method@inline plugin.` |
| 4 | `/enesi-method:demo` digitato bloccato (UserPromptExpansion, matcher `^enesi-method:`) | ✅ `UserPromptExpansion operation blocked by hook:` / `[& "/private/tmp/.../scripts/check.ps1" -Mode Gate; exit $LASTEXITCODE]: enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` / `Original prompt: /enesi-method:demo` | ✅ `UserPromptExpansion operation blocked by hook:` / `[& "C:\Users\Enesi srl\e2e\enesi-method-plugin/scripts/check.ps1" -Mode Gate; exit $LASTEXITCODE]: enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` / `Original prompt: /enesi-method:demo` |
| 5 | Agent `enesi-method:demo` bloccato | ✅ `PreToolUse:Agent hook error: [& ".../enesi-method-plugin/scripts/check.ps1" -Mode Gate; exit $LASTEXITCODE]: enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` | ✅ Claude ha riportato (percorso omesso nella citazione del modello): `enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` / `  - egm@egm : not installed` / `  - claude-code-setup@claude-plugins-official : not installed`; l'agente non e' partito (nessun `DEMO AGENT RAN`). Riga completa con percorso, dalla prova precedente (stessa VM): `PreToolUse:Agent hook error: [& "C:\Users\Enesi srl\e2e\enesi-method-plugin/scripts/check.ps1" -Mode Gate; exit $LASTEXITCODE]: enesi-method blocked enesi-method:demo: requirements not met. Run /enesi-method:check for details.` |
| 6 | Skill di altro plugin passa | ✅ `superpowers:brainstorming` caricata, non bloccata | ✅ stessa cartella e stesso `--plugin-dir` del 3-5: Claude cita la prima riga del contenuto restituito dal tool, `# Brainstorming`, e dice `Nothing from enesi-method blocked it` (SessionStart attivo, quindi il plugin era caricato) |
| 7 | `/enesi-method:check` mai bloccato | ✅ eseguito in `-p` di default (il tool shell ha lanciato `pwsh` senza richieste) con egm vecchio: output `enesi-method requirements are NOT met:` ... `Warning: graphify skill is out of date: run uv tool upgrade graphifyy`, nessun `blocked` | ✅ (gate diretto, non via Claude) `{"hook_event_name":"UserPromptExpansion","command_name":"enesi-method:check"}` e `{"hook_event_name":"PreToolUse","tool_name":"Skill","tool_input":{"skill":"enesi-method:check"}}` con `-Mode Gate`: `exit=0` entrambi. Via Claude, "check non bloccato dal gate" e' osservato SOLO nell'esecuzione con `--allowedTools PowerShell` (output del check ottenuto, nessun `blocked`); senza il flag lo script non parte per il permesso del tool (nota A), quindi li non si distingue dal gate |

Latenza (gate, campioni; `powershell.exe -NoProfile` / `pwsh`, misurata direttamente sullo script):
- Mac, non-method (skill di altro plugin): 3 campioni, 0,27-0,28 s. Mac, method (esegue `claude plugin list`): 1 campione, 1,16 s.
- VM, non-method: 5 campioni, 804-1040 ms (806, 833, 804, 901, 1040). VM, method (percorso con `claude plugin list`): 5 campioni, 1619-1755 ms (1619, 1671, 1755, 1667, 1678).

### Note e differenze dal design
- **A - DA DECIDERE/SISTEMARE PRIMA DEL RILASCIO (CTO).** Sulla VM in `-p`, `/enesi-method:check` senza `--allowedTools` non esegue lo script: Claude dice di non esserci riuscito (prima come processo PowerShell annidato, poi come comando diretto "che richiede approvazione") e ripiega sul messaggio di SessionStart. Messaggio esatto del tool PowerShell osservato quando si chiede di lanciare direttamente `& 'C:\Users\Enesi srl\e2e\enesi-method-plugin\scripts\check.ps1' -Mode Check` (senza spawn di `powershell.exe`): `This PowerShell command contains multiple operations. The following part requires approval: & 'C:\Users\Enesi srl\e2e\enesi-method-plugin\scripts\check.ps1' -Mode Check`. Quindi anche la chiamata diretta richiede approvazione in `-p`: evitare il processo annidato NON basta da solo. Con `--allowedTools PowerShell` lo script gira. IPOTESI (non verificata): il primo rifiuto dipende dal `powershell -NoProfile -ExecutionPolicy Bypass -File ...` di `commands/check.md` letto come PowerShell annidato; il testo esatto di quel primo rifiuto non e' stato catturato (parafrasato dal modello). In sessione interattiva l'utente vedrebbe una richiesta di permesso (non provato). Sul Mac il tool shell ha lanciato `pwsh` senza richieste in `-p`.
- Mac: il check segnala anche `Warning: graphify skill is out of date ...` (solo avviso, atteso).
- Percorso nel messaggio di blocco su Windows con slash misti (`C:\Users\Enesi srl\e2e\enesi-method-plugin/scripts/check.ps1`): funziona.
- Rumore preesistente sulla VM (non del plugin): hook SessionEnd bash di `caveman` eseguito da PowerShell -> ParserError su `||` su stderr (gia' in "Residui sulla VM").
- Matcher `^enesi-method:` di `UserPromptExpansion`: verificato funzionante, nessun debug log necessario.
- Pulizia: copie scratch rimosse (Mac e `%USERPROFILE%\e2e`), zip e script messi in `C:\ProgramData\enesiprobe\` rimossi.
