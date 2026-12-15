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
