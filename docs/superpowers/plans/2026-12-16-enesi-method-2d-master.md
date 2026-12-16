# enesi-method fase 2d (Master 1.5.0, eliminazione di laravel-method): piano di implementazione

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** plugin Master 1.5.0 senza dipendenze da `laravel-method`, senza agent-browser e con installer che non si fermano senza Node; `laravel-method` eliminato da `claude-skills` con avviso a chi lo ha ancora; `enesi-method` 0.5.0 che richiede il Master ≥ 1.5.0.

**Architecture:** due repository. In `claude-skills` la parte deterministica (avviso `obsolete`) va in `enesi-method-plugin/scripts/lib.ps1` dentro `Invoke-EnesiCheck`, guidata da `requirements.json`; il resto è testo e cancellazioni. Nel Master (`~/Apps/master-laravel-claude-plugin`) solo testo di skill/agente, installer e versioni.

**Tech Stack:** PowerShell 5.1 / pwsh 7, bash, plugin Claude Code (skill, agenti, marketplace).

**Spec:** `docs/superpowers/specs/2026-12-16-enesi-method-2d-master-design.md`

## Global Constraints
- PowerShell **5.1** (niente `??`, `?.`, ternario, `-AsHashtable`); `lib.ps1` e test **solo ASCII**; output dello script ASCII inglese; testi per Claude e documenti in italiano con accenti.
- L'avviso `obsolete` **non blocca mai**: non entra nei `Problems`, il gate non restituisce 2 per lui.
- Comando di rimozione come per EGM: `claude plugin uninstall <id> --scope <scope>`, preceduto da `cd "<projectPath>"; ` per gli scope non `user` con `projectPath`.
- Master: si lavora sul branch **`release-1.5.0`** creato da `release-1.4.0`; versione **1.5.0** in `.claude-plugin/plugin.json` e `package.json`. Nessun push, nessun merge su `main` (li fa il CTO).
- `claude-skills`: branch `laravel-method-plugin-draft`, nessun push.
- Le copie di `systematic-debugging` e `verification-before-completion` già presenti in `~/.claude/skills/` non si toccano; `agent-browser` resta nella lista delle copie legacy da ripulire.
- Prove nel browser: Claude in Chrome o Playwright, finestra sempre visibile; mai agent-browser.
- Mai modificare la configurazione Claude o i plugin dell'utente durante le prove; mai toccare progetti reali in `~/Web`.
- Commit con trailer `Claude-Session: https://claude.ai/code/session_01NGj8kJdZiBZdBdwqgrjrUV`.

## Review Focus
1. `laravel-method` installato in scope `local` per un progetto: avviso con `cd "<percorso>"; claude plugin uninstall laravel-method@enesi-claude-skills --scope local` (Task 1).
2. Elenco plugin illeggibile (`claude plugin list` fallisce): nessun avviso `obsolete` spurio, resta l'errore attuale (Task 1).
3. `install.ps1` su Windows senza Node: arriva a fine script senza eccezioni, con il messaggio "Node non trovato" (Task 5).
4. Checklist unificata: ogni punto oggi solo nell'agente (classi base `Crud`, FK translations con nome esplicito, campo `draft`) presente nella skill `master-review` (Task 4).
5. Nessun rimando residuo a `laravel-method` o `agent-browser` nei due repository, salvo CHANGELOG/attribuzioni storiche e lista legacy degli installer (Task 6).

---

### Task 1: Avviso `obsolete` e requisito Master 1.5.0 (enesi-method)

**Files:** Modify `enesi-method-plugin/scripts/lib.ps1` (`Invoke-EnesiCheck`; nuova `Get-ObsoleteWarnings`), `enesi-method-plugin/requirements.json`; Test `enesi-method-plugin/tests/plugins.tests.ps1`, `enesi-method-plugin/tests/modes.tests.ps1`, `enesi-method-plugin/tests/onboarding-modes.tests.ps1` (versione Master dei test)

**Interfaces:**
- Produces: `requirements.json` chiave `obsolete`: array di `{ "id": "laravel-method@enesi-claude-skills", "why": "replaced by enesi-method (tdd, consegna, revisore)" }`.
- Produces: `Get-ObsoleteWarnings([object[]]$entries, [object[]]$obsolete) -> [string[]]`: una riga per ogni copia installata (qualunque scope, abilitata o no) di un id in `$obsolete`: `<id> : obsolete (<why>); remove it with: <cmd>`.
- `Invoke-EnesiCheck`: se l'elenco plugin è leggibile, le righe vanno in `$warnings` (Check: `Warning: ...`; Gate: `enesi-method warning: ...` su stderr con exit 0 se non ci sono problemi); in `Hook` vengono stampate su stdout come `enesi-method warning: <riga>` anche quando i requisiti sono a posto. `conditional` master-laravel: `min` `1.5.0`.

- [ ] **Step 1: test che falliscono**
  - `obsolete: user scope -> warning with uninstall command` → entries con `{"id":"laravel-method@enesi-claude-skills","version":"1.0.0","scope":"user","enabled":true}`; una riga che contiene `claude plugin uninstall laravel-method@enesi-claude-skills --scope user`.
  - `obsolete: local scope -> cd into the project first` → `scope local`, `projectPath /p/x` → riga che contiene `cd "/p/x"; claude plugin uninstall laravel-method@enesi-claude-skills --scope local`.
  - `obsolete: not installed -> no warning`; `obsolete: other id with same name from another marketplace -> no warning` (`laravel-method@altro`).
  - `check.ps1 Check: obsolete plugin -> requirements OK plus warning, exit 0` (runner finto come in `modes.tests.ps1`, lista valida + laravel-method).
  - `check.ps1 Hook: obsolete plugin -> warning on stdout, exit 0`; `Gate: obsolete only -> exit 0, warning on stderr`.
  - `check: plugin list unreadable -> no obsolete warning` (runner che fallisce su `claude`).
  - `conditional: master 1.4.0 on a master-laravel project -> below 1.5.0` (problema con il comando di rimozione), aggiornando i test che usano 1.4.0 come versione valida a 1.5.0.
- [ ] **Step 2:** `pwsh -NoProfile -File enesi-method-plugin/tests/run.ps1` → i nuovi FAIL, gli altri PASS.
- [ ] **Step 3:** implementa `Get-ObsoleteWarnings` (stessa costruzione del comando di `Test-PluginRule`) e il collegamento in `Invoke-EnesiCheck`; aggiorna `requirements.json`.
- [ ] **Step 4:** suite completa → PASS.
- [ ] **Step 5:** commit `feat(enesi-method): avviso per laravel-method ancora installato; Master >= 1.5.0`.
- [ ] **Step 6 (VM, controller):** suite sotto PS 5.1 → PASS.

### Task 2: Eliminazione di `laravel-method` e documentazione di `enesi-method` 0.5.0

**Files:** Delete `laravel-method-plugin/`; Modify `.claude-plugin/marketplace.json` (voce `laravel-method` tolta; descrizione `enesi-method` invariata salvo versione se c'è), `README.md` del repository (indice, installazione, tabella, sezione `laravel-method` sostituita da una riga "rimosso in favore di enesi-method" nel changelog, albero), `enesi-method-plugin/README.md` (versione 0.5.0, "Requisiti": Master ≥ 1.5.0 e avviso `obsolete`; rimuovi la riga di roadmap su `laravel-method`), `enesi-method-plugin/skills/onboarding/SKILL.md` (versione minima Master 1.5.0), `enesi-method-plugin/.claude-plugin/plugin.json` (`0.5.0`), `enesi-method-plugin/THIRD_PARTY_NOTICES.md` (le righe "via the `laravel-method-...`" restano come provenienza storica: aggiungi "(plugin removed in 0.5.0)")

**Interfaces:** Consumes: Task 1 (`obsolete`, `min` 1.5.0).

- [ ] **Step 1:** applica le modifiche.
- [ ] **Step 2:** verifica: `grep -rn 'laravel-method' --exclude-dir=.git --exclude-dir=docs --exclude-dir=.superpowers .` → solo `THIRD_PARTY_NOTICES.md`, `skills/tdd/SKILL.md` (`metadata.origin`), changelog del README, `requirements.json` (voce `obsolete`), test del Task 1; `python3 -c "import json;json.load(open('.claude-plugin/marketplace.json'))"` → nessun errore; `claude plugin validate enesi-method-plugin` se disponibile.
- [ ] **Step 3:** commit `chore: rimosso il plugin laravel-method; enesi-method 0.5.0`.

### Task 3: Master 1.5.0, rimandi a enesi-method

**Files (repo `~/Apps/master-laravel-claude-plugin`):** branch `release-1.5.0` da `release-1.4.0`; Modify `skills/master-tdd/SKILL.md`, `skills/master-verify/SKILL.md`, `CLAUDE.md` (§ 3 e fallback alla riga ~40), `README.md` (righe ~141-145, ~164-166)

- [ ] **Step 1:** `git -C ~/Apps/master-laravel-claude-plugin checkout -b release-1.5.0 release-1.4.0`.
- [ ] **Step 2:** `master-tdd`: descrizione e corpo rimandano a `enesi-method:tdd` (metodo generico, si applica se il profilo ha `verify.test`); se manca, dirlo e proseguire con le regole del Master.
- [ ] **Step 3:** `master-verify` come da design punto 2: verifica generica = `/enesi-method:consegna`; override del Master invariati; lista breve `composer validate` e `php artisan migrate --pretend` (da `private/`); sicurezza e revisione = revisore di `enesi-method` (dalla consegna) e agente `master-reviewer`. Esito finale invariato.
- [ ] **Step 4:** `CLAUDE.md` § 3 "Metodo di lavoro: plugin `enesi-method`": installazione `claude plugin marketplace add enesisrl/claude-skills` + `claude plugin install enesi-method@enesi-claude-skills` (verifica l'identificativo del repo dal remote di `~/Apps/claude-skills`, `git -C ~/Apps/claude-skills remote -v`), command `/enesi-method:progetta`, `/enesi-method:consegna`, skill `enesi-method:tdd`; fallback "se non è disponibile, dillo e prosegui" invariato. README: stesse sostituzioni.
- [ ] **Step 5:** verifica: `grep -rn 'laravel-method' ~/Apps/master-laravel-claude-plugin --exclude-dir=.git` → solo `CHANGELOG.md`.
- [ ] **Step 6:** commit (nel repo Master) `master 1.5.0: metodo generico da enesi-method (tdd, consegna, revisore)`.

### Task 4: Master, checklist di revisione unica

**Files (repo Master):** Modify `skills/master-review/SKILL.md`, `agents/master-reviewer.md`

- [ ] **Step 1:** confronta i "Punti critici" dell'agente con la checklist della skill; porta nella skill i punti mancanti (almeno: classi base dei moduli `Crud\Controllers\AdminController` e `Crud\Classes\Module`, solo il Model su `Base\Models\Model`; audit fields `string(36)` mai `uuid()`; campo `draft` mai nel form e filtrato `= 0`; FK translations `string('<modulo>_id', 36)` con nome FK esplicito; namespace `Master\Modules\<Nome>\`; mai `vendor/`), senza duplicati.
- [ ] **Step 2:** agente: frontmatter invariato (`tools: Read, Grep, Glob`, `skills: master-review`); corpo = ruolo in sola lettura, metodo (carica la skill, identifica i file, applica la checklist), "usa il formato di report della skill `master-review`", cita sempre `file:riga`. Nessuna lista di punti nell'agente.
- [ ] **Step 3:** skill: in testa una riga "per molti file, o dentro `/enesi-method:consegna`, usa l'agente `master-reviewer`".
- [ ] **Step 4:** verifica: `grep -c 'Crud' skills/master-review/SKILL.md` ≥ 1, `grep -c 'nmt_fk\|_id., 36' skills/master-review/SKILL.md` ≥ 1, `wc -l agents/master-reviewer.md` minore di prima.
- [ ] **Step 5:** commit `master 1.5.0: checklist di revisione solo nella skill master-review`.

### Task 5: Master, via agent-browser e installer senza Node

**Files (repo Master):** Delete `skills/agent-browser/`; Modify `install.ps1`, `install.sh`, `README.md`, `skills/master-upgrade/references/trappole.md` (riga ~119)

- [ ] **Step 1:** togli la skill e il passo 4 (CLI e binari) dei due installer e le voci nel riepilogo finale; `agent-browser` resta in `LegacySkills`/`LEGACY_SKILLS`. README: righe su agent-browser tolte; dove servono prove nel browser, rimando a Claude in Chrome o Playwright, finestra visibile. `trappole.md`: "con Claude in Chrome o Playwright".
- [ ] **Step 2:** installer: togli `systematic-debugging` e `verification-before-completion`; `tailwind-design-system` solo se `npx` c'è (`Get-Command npx -ErrorAction SilentlyContinue` / `command -v npx`), altrimenti `[INFO] Node non trovato: skill tailwind-design-system saltata (installa Node e rilancia)`; intestazione "Richiede: Claude Code CLI; Node.js facoltativo". Riepilogo finale aggiornato.
- [ ] **Step 3:** verifica Mac: `bash -n install.sh` e `pwsh -NoProfile -Command "[ScriptBlock]::Create((Get-Content -Raw install.ps1)) | Out-Null"` → nessun errore di sintassi.
- [ ] **Step 4 (VM, controller):** copia `install.ps1` sulla VM (senza Node) in una cartella di prova con un `claude.cmd` finto in testa al PATH (stampa gli argomenti, exit 0); `powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1` → arriva a "Installazione completata", contiene "Node non trovato", exit 0.
- [ ] **Step 5:** commit `master 1.5.0: tolto agent-browser; installer senza Node`.

### Task 6: Master 1.5.0, versione e controllo finale

**Files (repo Master):** Modify `.claude-plugin/plugin.json`, `package.json`, `CHANGELOG.md`

- [ ] **Step 1:** versione `1.5.0` nei due file; voce `1.5.0` in testa al CHANGELOG: include la 1.4.0 non pubblicata (comandi assorbiti nelle skill, requisiti di lavoro, `master-tdd` e `master-verify`) e la 2d (rimandi a `enesi-method`, checklist unica, via agent-browser, installer senza Node).
- [ ] **Step 2:** verifica: `grep -rn 'laravel-method\|agent-browser' --exclude-dir=.git .` → solo `CHANGELOG.md` e le liste legacy degli installer; `claude plugin validate .` se disponibile.
- [ ] **Step 3:** commit `master 1.5.0: versione e changelog`.
