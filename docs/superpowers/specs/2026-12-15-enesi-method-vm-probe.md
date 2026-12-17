# enesi-method: istruzioni per le sonde sulla VM Windows

Per chi esegue le sonde. Ogni passo ha i comandi da copiare in PowerShell e, sotto, **Cosa incollare indietro**. Riferimenti: design `2026-12-15-enesi-method-requirements-design.md` (sezione "Sonde sulla VM Windows"), esiti Mac `2026-12-15-enesi-method-probes.md`.

Regole generali:
- La VM resta **pulita**: solo l'installer nativo, senza Node e senza Git. Fai due **snapshot**: **S0** = VM appena pulita, prima del passo 1 (senza Claude Code); **S2** = dopo i passi 1 e 2 (installer nativo, login fatto, repo in `C:\probe\repo`). I passi 3-7 vanno eseguiti su S2; i passi 8 e 10 cambiano la macchina, quindi fai prima il passo 3-7 e 9, poi 8 e 10 (se vuoi, torna a S2 tra l'uno e l'altro). Il passo 11 usa S0.
- Usa **Windows PowerShell 5.1** (`powershell.exe`, quello che parte da Start). Non installare PowerShell 7: se sulla VM c'e', segnalalo nel modulo finale.
- I log delle sonde finiscono in `$env:TEMP`: `probe-method.log` e `probe-ps1.log`.
- I comandi `claude -p ...` vanno lanciati con `$null |` davanti, per dare uno stdin vuoto (su Mac era `< /dev/null`).
- Se un passo fallisce, **non aggirarlo**: incolla l'errore intero e vai avanti.

## 1. Preparazione della VM pulita
```powershell
# Installer nativo ufficiale di Claude Code (documentato da Anthropic). Nessun Node, nessun Git.
irm https://claude.ai/install.ps1 | iex
```
Chiudi e riapri PowerShell, poi fai il login (`claude`, segui il browser, esci con `/exit`). Controlli:
```powershell
$PSVersionTable.PSVersion; $PSVersionTable.PSEdition
claude --version
Get-Command node, git, pwsh -ErrorAction SilentlyContinue   # deve restare vuoto
Get-ExecutionPolicy -List
[Environment]::OSVersion.Version
```
**Cosa incollare indietro**: l'output di tutti i comandi sopra (versione PowerShell, versione Claude Code, execution policy per ogni ambito, versione di Windows). Se `node`, `git` o `pwsh` risultano presenti, scrivilo.

## 2. Portare il repo sulla VM senza Git
Il repo `enesisrl/claude-skills` potrebbe essere privato: in quel caso il download dal browser della VM richiede il login GitHub; in alternativa copia la cartella dal Mac (zip) dentro la VM.
```powershell
New-Item -ItemType Directory C:\probe -Force | Out-Null
# Opzione A (repo pubblico o browser della VM loggato): scarica nel browser
#   https://github.com/enesisrl/claude-skills/archive/refs/heads/laravel-method-plugin-draft.zip
# e salvalo come C:\probe\repo.zip
# Opzione B: copia sulla VM uno zip del repo fatto sul Mac, sempre come C:\probe\repo.zip
Expand-Archive C:\probe\repo.zip C:\probe\repo -Force
Get-ChildItem C:\probe\repo
$R = (Get-ChildItem C:\probe\repo -Directory | Select-Object -First 1).FullName   # cartella radice del repo
$R
Get-ChildItem "$R\docs\superpowers\probes"
Get-Item "$R\docs\superpowers\probes\probe-method\x.ps1" -Stream *   # c'e' un flusso Zone.Identifier?
```
**Cosa incollare indietro**: il contenuto di `C:\probe\repo`, il valore di `$R`, la lista delle sonde (devono esserci `probe-method` e `probe-method-ps1`) e l'output di `-Stream *` (serve a sapere se i file portano il "mark of the web" che la policy `RemoteSigned` blocca; con l'estrazione da Esplora risorse "Estrai tutto" potrebbe comparire: se vuoi, ripeti l'estrazione cosi' e confronta).

## 3. `marketplace add` senza Git
```powershell
claude plugin marketplace add enesisrl/claude-skills
claude plugin marketplace list
```
Se il primo comando fallisce (atteso senza Git) prova la forma con cartella locale e poi rimuovi:
```powershell
claude plugin marketplace add "$R"
claude plugin marketplace list
claude plugin marketplace remove claude-skills   # il nome esatto lo dice `marketplace list`
claude plugin marketplace list
```
**Cosa incollare indietro**: output e codice di uscita (`$LASTEXITCODE` subito dopo ogni comando) dei due `add`, e la lista dei marketplace prima/dopo. Annota se l'errore del primo `add` cita Git.

## 4. Le tre sonde del Task 1 con `--plugin-dir`
Cartella di lavoro pulita e scheda di lavoro: la sonda usa `CLAUDE_PROJECT_DIR`.
```powershell
New-Item -ItemType Directory C:\probe\work -Force | Out-Null
Set-Location C:\probe\work
$PM = "$R\docs\superpowers\probes\probe-method"
Remove-Item "$env:TEMP\probe-method.log" -ErrorAction SilentlyContinue

# 4a. Skill (PreToolUse, exit 2 atteso: bloccata)
$null | claude --plugin-dir $PM -p "Invoke the skill probe-method:hello and report its output." --model haiku --max-turns 3

# 4b. Slash command bloccato (UserPromptExpansion, exit 2 atteso)
$null | claude --plugin-dir $PM -p "/probe-method:ping" --model haiku --max-turns 3

# 4c. Controllo negativo: /probe-method:other NON deve essere bloccato (atteso OTHER-PROBE)
$null | claude --plugin-dir $PM -p "/probe-method:other" --model haiku --max-turns 3

# 4d. Subagente (PreToolUse su Agent, exit 2 atteso)
$null | claude --plugin-dir $PM -p "Use the Agent tool with subagent_type probe-method:watcher to run it and report its output." --model haiku --max-turns 3

Get-Content "$env:TEMP\probe-method.log"
```
Cosa leggere nel log (una riga per evento: `SS` = SessionStart, `PTU` = PreToolUse, `UPE` = UserPromptExpansion; `ED`/`V` = edizione e versione di PowerShell; `PD` = `CLAUDE_PROJECT_DIR`; `JSON` = stdin dell'hook). Dopo ogni evento ci sono due righe di prova: `ROOT=True` (prova senza script: `${CLAUDE_PLUGIN_ROOT}` e' stato espanso e `x.ps1` esiste) e `ROOT OK (x.ps1 partito)` (lo script e' stato eseguito, quindi soggetto alla execution policy). **`ROOT=True` senza `ROOT OK` = la policy ha bloccato `x.ps1`**; `ROOT=False` = variabile non espansa o percorso sbagliato. Sul Mac: `ED=Core`, `ROOT=True` e `ROOT OK` presenti, 4a/4b/4d bloccati con il messaggio `PROBE BLOCCO ...`, 4c risponde normalmente, nessun `UPE` per `other`.

**Cosa incollare indietro**: l'output di ognuno dei quattro lanci (in particolare se 4a, 4b, 4d risultano bloccati e se 4c risponde) e **tutto** il log. Se il log manca o un hook non e' partito, incolla anche `claude --debug-file C:\probe\dbg.log` rilanciando 4a e il contenuto di `C:\probe\dbg.log`.

## 5. Probe `.ps1` e execution policy
Il plugin `probe-method-ps1` lancia un file `.ps1` in due forme: A = `& "${CLAUDE_PLUGIN_ROOT}/hook.ps1"` (con `exit $LASTEXITCODE`, perche' con `-Command` l'exit di uno script non e' garantito) e B = `powershell -NoProfile -ExecutionPolicy Bypass -File ...`. `SessionStart` le prova entrambe; `PreToolUse` su `Skill` usa A, su `Agent` usa B; entrambe escono 2 per provare il blocco.
```powershell
$P2 = "$R\docs\superpowers\probes\probe-method-ps1"
Remove-Item "$env:TEMP\probe-ps1.log" -ErrorAction SilentlyContinue
Get-ExecutionPolicy -List

$null | claude --plugin-dir $P2 -p "Use the Skill tool with skill name probe-method-ps1:nothing once and report the result." --model haiku --max-turns 3
$null | claude --plugin-dir $P2 -p "Use the Agent tool with subagent_type general-purpose, prompt 'say hi', and report the result." --model haiku --max-turns 3
Get-Content "$env:TEMP\probe-ps1.log"

# Controllo diretto, fuori da Claude: lo script parte con la policy di default?
$null | powershell -NoProfile -File "$P2\hook.ps1" -Form direct-default
$null | powershell -NoProfile -ExecutionPolicy Bypass -File "$P2\hook.ps1" -Form direct-bypass
Get-Content "$env:TEMP\probe-ps1.log"
```
Interpretazione: nel log `PS1 evt=... form=A` e `form=B` (con `evt` = evento, `tool` = nome del tool) compaiono solo se lo script e' davvero partito; se la policy lo blocca, manca la riga e l'errore (`running scripts is disabled on this system` / `non e' possibile caricare il file ... l'esecuzione di script e' disabilitata`) compare nell'output del lancio o nel debug. Per il blocco: la skill deve risultare bloccata (forma A) e il subagente pure (forma B).

**Cosa incollare indietro**: `Get-ExecutionPolicy -List`, l'output dei due lanci `claude`, il log `probe-ps1.log` (prima e dopo i controlli diretti), l'esito esatto dei due comandi diretti (errore di policy o no). Se la forma A viene bloccata dalla policy e la B no (o viceversa), dillo esplicitamente.

## 6. Tempo di `claude plugin list --json` e come si lancia `claude`
```powershell
Set-Location C:\probe\work
1..3 | ForEach-Object { (Measure-Command { claude plugin list --json | Out-Null }).TotalSeconds }
claude plugin list --json | Select-Object -First 5
(Measure-Command { powershell -NoProfile -Command "exit 0" }).TotalSeconds   # costo di avvio di powershell.exe
```
**Cosa incollare indietro**: i tre tempi, i tempi di avvio di `powershell.exe`, e le prime righe del JSON (anche se la lista e' vuota `[]`). Se `claude` non risponde o stampa altro che JSON, incolla l'output.

## 7. Che cos'e' `claude` nel PATH (shim)
```powershell
Get-Command claude -All | Format-List Name, CommandType, Source, Version
where.exe claude
(Get-Command claude).Source | ForEach-Object { Get-Item $_ | Select-Object FullName, Extension, Length }
```
**Cosa incollare indietro**: l'output. Ci serve il `CommandType` (`Application` = .exe, `ExternalScript` = .ps1, ecc.) e l'estensione.

## 8. `graphify install` e dove mette la skill (solo se scegli di installare uv e graphify)
Facoltativo: modifica la VM. Fallo dopo lo snapshot S2 e usa solo `winget`.
```powershell
winget install --id astral-sh.uv -e
# riapri PowerShell
uv tool install graphifyy
Get-Command graphify
graphify --version
Get-ChildItem Env:CLAUDE_CONFIG_DIR -ErrorAction SilentlyContinue
graphify install
Get-ChildItem "$env:USERPROFILE\.claude\skills" -Recurse -Filter SKILL.md -ErrorAction SilentlyContinue | Select-Object FullName
# se non e' li', cercala ovunque sotto il profilo
Get-ChildItem $env:USERPROFILE -Recurse -Filter SKILL.md -ErrorAction SilentlyContinue | Where-Object FullName -match graphify | Select-Object FullName
```
**Cosa incollare indietro**: output di `graphify --version` (nota se stampa avvisi su stderr), di `graphify install`, e i percorsi trovati per la skill. Se salti il passo scrivi "non fatto".

## 9. PowerShell 5.1: comando nativo che scrive su stderr ed esce 0
Caso reale: l'avviso di drift di `graphify --version`. Con `$ErrorActionPreference='Stop'` in 5.1 puo' diventare un'eccezione. Test autonomo, senza graphify:
```powershell
@'
$ErrorActionPreference = 'Stop'
$m = $args[0]
try {
  if ($m -eq 'plain')    { cmd /c "echo warn 1>&2 & exit 0" }
  if ($m -eq 'merge')    { cmd /c "echo warn 1>&2 & exit 0" 2>&1 | Out-Null }
  if ($m -eq 'capture')  { $o = cmd /c "echo warn 1>&2 & exit 0" 2>&1; "captured: $o" }
  "RESULT mode=$m OK exit=$LASTEXITCODE"
} catch { "RESULT mode=$m EXCEPTION: $($_.Exception.Message)" }
'@ | Set-Content C:\probe\stderr-test.ps1

# (a) nella console
foreach ($m in 'plain','merge','capture') { powershell -NoProfile -ExecutionPolicy Bypass -File C:\probe\stderr-test.ps1 $m }

# (b) come in un hook: stdout e stderr del processo catturati da un genitore
foreach ($m in 'plain','merge','capture') {
  Start-Process powershell -NoNewWindow -Wait -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File C:\probe\stderr-test.ps1 $m" `
    -RedirectStandardOutput "C:\probe\o-$m.txt" -RedirectStandardError "C:\probe\e-$m.txt"
  "--- $m"; Get-Content "C:\probe\o-$m.txt"; "stderr:"; Get-Content "C:\probe\e-$m.txt"
}
```
**Cosa incollare indietro**: tutto l'output di (a) e (b). Ci interessa se compare `EXCEPTION` per qualche modo (soprattutto `merge` e `capture`) e in quali condizioni (console vs processo con output reindirizzato).

## 10. Superpowers senza Git Bash, Ponytail e Caveman senza Node
Dalla cartella di lavoro, installando a livello `local` (solo per `C:\probe\work`). Se `marketplace add` fallisce per mancanza di Git, annotalo (e' gia' emerso al passo 3) e passa alla voce successiva: non installare Git in questa passata.
```powershell
Set-Location C:\probe\work
claude plugin marketplace list
claude plugin install superpowers@claude-plugins-official --scope local
# Senza Git i marketplace GitHub falliranno (come al passo 3): prova prima la forma normale e annota l'errore...
claude plugin marketplace add DietrichGebert/ponytail
claude plugin marketplace add JuliusBrussee/caveman
# ...poi scarica gli ZIP dal browser (branch predefinito; se il nome del branch non e' main, usa quello giusto):
#   https://github.com/DietrichGebert/ponytail/archive/refs/heads/main.zip   -> C:\probe\ponytail.zip
#   https://github.com/JuliusBrussee/caveman/archive/refs/heads/main.zip     -> C:\probe\caveman.zip
Expand-Archive C:\probe\ponytail.zip C:\probe\ponytail -Force
Expand-Archive C:\probe\caveman.zip C:\probe\caveman -Force
$PT = (Get-ChildItem C:\probe\ponytail -Directory | Select-Object -First 1).FullName
$CV = (Get-ChildItem C:\probe\caveman -Directory | Select-Object -First 1).FullName
claude plugin marketplace add "$PT"
claude plugin marketplace add "$CV"
claude plugin marketplace list     # annota i nomi dei marketplace e dei plugin
claude plugin install ponytail@ponytail --scope local   # usa i nomi mostrati da marketplace list se diversi
claude plugin install caveman@caveman --scope local
claude plugin list --json | Select-String '"id"|"enabled"|"scope"'
# Osserva gli errori all'avvio della sessione: debug su file, un turno.
$null | claude --debug-file C:\probe\dbg-plugins.log -p "Rispondi solo: ok" --model haiku --max-turns 1
Select-String -Path C:\probe\dbg-plugins.log -Pattern 'hook|SessionStart|node|bash|error|fail' | Select-Object -First 60 | ForEach-Object { $_.Line }
```
Se l'id di Superpowers non esiste in `claude-plugins-official`, guarda l'elenco con `claude plugin marketplace list` e prova l'id che il marketplace offre (sul Mac e' `superpowers@anthropic-plugin-directory`); annota quale funziona.
Poi apri una sessione interattiva `claude` in `C:\probe\work` e copia **a mano** ogni messaggio di errore degli hook di `SessionStart` che compare in cima (poi `/exit`).

**Cosa incollare indietro**: l'output di ogni `install` e `marketplace add` (con esito), la lista plugin, le righe filtrate del debug e gli errori visti a schermo all'avvio. Distingui: errori per `node` mancante (Ponytail, Caveman) e per `bash` mancante (Superpowers). Annota se le skill dei plugin comunque compaiono (`/help` o `/skills`).

## 11. Passata opzionale: Claude Code installato via npm
Richiede Node: **e' una passata separata e opzionale**, da fare per ultima. Ripristina lo snapshot **S0** (VM pulita, senza installer nativo, senza i plugin del passo 10) per non avere due `claude` in conflitto; poi rifai **solo il passo 2** (repo in `C:\probe\repo`, `$R`). Se non puoi usare S0, disinstalla il nativo e annotalo.
```powershell
winget install --id OpenJS.NodeJS.LTS -e
# riapri PowerShell
node --version; npm --version
npm install -g @anthropic-ai/claude-code
Get-Command claude -All | Format-List Name, CommandType, Source
where.exe claude
Get-Content (Get-Command claude).Source -TotalCount 8       # e' uno script? (claude.ps1 / claude.cmd)
claude --version
Get-ExecutionPolicy -List
# Ripeti il passo 5 (probe .ps1) e il passo 6 (tempo di claude plugin list --json) con questo claude.
```
Prova anche la forma che parte da `cmd` (uno shim `.ps1` puo' essere bloccato dalla policy, uno `.cmd` no):
```powershell
cmd /c "claude --version"
claude --version
```
**Cosa incollare indietro**: `Get-Command claude -All`, le prime righe dello shim, l'esito di `claude --version` da PowerShell e da `cmd`, e i risultati ripetuti dei passi 5 e 6. Segnala se `claude` da PowerShell risulta bloccato con l'errore di policy.

## Modulo dei risultati (da compilare e rimandare)
```
VM: Windows ___ build ___ | PowerShell ___ | pwsh presente: si/no | Node: no | Git: no
Claude Code nativo versione ___ | execution policy (-List): ___

P1 installer nativo senza Node/Git funziona:            si / no    note:
P2 repo senza Git (ZIP/copia):                           ok / problemi   MOTW sul file: si / no
P3 marketplace add enesisrl/claude-skills senza Git:     ok / errore (testo) ; con cartella locale: ok / errore
P4 hooks.json con "shell":"powershell":                  accettato / no ; ED=___ V=___
P4 ${CLAUDE_PLUGIN_ROOT} tra doppi apici, x.ps1 partito: si / no (ROOT OK nel log)
P4 CLAUDE_PROJECT_DIR impostata:                         si (valore ___) / no
P4a skill bloccata (PreToolUse, exit 2):                 si / no ; tool_input.skill = ___
P4b /probe-method:ping bloccato (UserPromptExpansion):   si / no ; command_name = ___
P4c /probe-method:other non bloccato (controllo):        si / no
P4d subagente bloccato; tool_input.subagent_type = ___   si / no
P5 .ps1 con policy di default: forma A (& script)        parte / bloccato (errore ___) ; exit 2 propagato: si / no
P5 .ps1 forma B (-ExecutionPolicy Bypass -File)          parte / bloccato ; exit 2 propagato: si / no
P5 invocazione che funziona (per il Task 7):             A / B / nessuna  -> se nessuna: STOP, riaprire la scelta del runtime
P6 claude plugin list --json:                            ___ s / ___ s / ___ s ; powershell.exe avvio ___ s
P7 claude nel PATH:                                      CommandType ___ , estensione ___
P8 graphify install mette la skill in:                   ___ (oppure: non fatto)
P9 PS 5.1 stderr + exit 0 con Stop:                      console: ok/eccezione ; processo reindirizzato: ok/eccezione ; modi che rompono: ___
P10 Superpowers senza Git Bash:                          funziona / errore ___ ; id marketplace ok: ___
P10 Ponytail senza Node:                                 skill ok si/no ; errore hook: ___
P10 Caveman senza Node:                                  skill ok si/no ; errore hook: ___
P11 (opzionale) claude via npm: shim ___ ; policy lo blocca: si/no ; hook .ps1 A/B: ___ ; list --json ___ s
Altro / sorprese:
```
