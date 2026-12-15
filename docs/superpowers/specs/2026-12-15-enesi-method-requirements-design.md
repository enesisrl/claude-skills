# enesi-method: fase 1, verifica dei requisiti

## Intento
Enesi deve poter garantire un metodo di sviluppo unico e certificato. Decide il CTO.
"Certificato" = **verificabile**: un controllo deterministico dice se uno sviluppatore è a norma, e Claude Code (non il modello) blocca il metodo finché non lo è.
Prima fase del nuovo plugin aziendale `enesi-method`. `laravel-method` verrà eliminato e i suoi contenuti generalizzati dentro `enesi-method`, validi per ogni architettura: progetto separato, fuori scope qui.

## Piattaforme (requisito zero)
Colleghi su **Windows nativo**, il CTO su **Mac**. Un solo script, due OS.
Dalle docs ufficiali: Node non è garantito con l'installer nativo (inferenza, non frase esplicita); Git for Windows è raccomandato ma opzionale; la shell di default degli hook è Git Bash se presente, altrimenti PowerShell. Non si sa come abbiano installato Claude Code i colleghi.

**Runtime: PowerShell, sintassi compatibile 5.1** (presente su ogni Windows supportato). Tutti gli hook con `"shell": "powershell"` esplicito. Una sola implementazione, niente coppia bash + PowerShell.
- **Verificato sul Mac** (sonda usa-e-getta): `"shell": "powershell"` esegue `pwsh` (PowerShell Core 7.7.1, installato). Su Windows è da sondare sulla VM.

## Requisiti obbligatori per ogni sviluppatore
1. **EGM**: plugin `egm@egm` (google/elephant-goldfish-model).
2. **Graphify**: CLI `graphify` nel PATH (pacchetto PyPI `graphifyy`) + skill in `<home>/.claude/skills/graphify/SKILL.md`, con `<home>` = `$HOME` / `%USERPROFILE%` (o `CLAUDE_CONFIG_DIR` se impostata). Dove la mette `graphify install` su Windows: da verificare sulla VM.
3. **claude-code-setup**: plugin `claude-code-setup@claude-plugins-official` (non esiste un command `/claude-code-setup`: il plugin espone la skill `claude-automation-recommender`).

**Regola per i plugin (1 e 3)**, da `claude plugin list --json` lanciato dalla cartella del progetto:
- **abilitato** = almeno una voce dell'id con `enabled: true`. Verificato: `enabled` vale per id e dipende dalla cartella corrente (da `claude-skills` le 3 voci `egm` sono `false`; da `Web/passaporto-prodotto` sono tutte `true`, anche quella di un altro progetto). Niente confronto con `projectPath`; `projectEnabled` si ignora (è `false` anche dove `enabled` è `true`).
- **versione** = **tutte** le voci dell'id ≥ minima (decisione del CTO). Una copia vecchia blocca; il messaggio indica la voce e come rimuoverla: dalla sua `projectPath`, `claude plugin uninstall <id> --scope <scope>` (le opzioni esistono, da `--help`; **non verificato** quale voce rimuova davvero: da provare su un plugin di prova, non sulle voci `egm` reali). Sul Mac del CTO oggi la 0.1.1 in `Contenuti/emanuele` blocca.
- si confronta solo la parte numerica `X.Y.Z` (`1.0.0-b5b01ac4f889` → `1.0.0`): `[version]` di PowerShell 5.1 non legge i suffissi. Se nemmeno quella è leggibile: **non a norma**.
- `claude` che non risponde o output non JSON: **non a norma**, con messaggio esplicito. Timeout interno sulla chiamata.

**Cartella del progetto**: `CLAUDE_PROJECT_DIR` (verificato: è impostata negli hook) o il campo `cwd` dell'input dell'hook; per il command manuale, la cartella corrente. Niente `git rev-parse`.

## Lo script: `scripts/check.ps1`, tre modalità
- **`-Mode Check`** (command manuale): elenco di ciò che manca con i comandi di installazione **per OS** (es. `winget install astral-sh.uv` su Windows, `brew` su Mac; l'id completo `claude-code-setup@claude-plugins-official`); exit 0 se a norma, 1 se no.
- **`-Mode Hook`** (`SessionStart`): se non a norma stampa l'avviso su stdout ed esce **sempre 0**, perché da docs solo lo stdout con exit 0 entra nel contesto di Claude. L'avviso dice a Claude di mostrare i comandi e di **non eseguirli**. Se a norma, silenzio.
- **`-Mode Gate`** (blocco, vedi sotto): exit 0 se la chiamata non riguarda il metodo o se a norma; **exit 2** con il motivo su stderr se non a norma.
- **Fail-closed sul metodo**: in `-Mode Gate`, una volta riconosciuta una chiamata del metodo, ogni errore (eccezione, `claude` assente, JSON illeggibile da `claude`) esce **2**, mai 1 (dettagli in "Il gate"). Verificato sul Mac: un hook `PreToolUse` che esce **1 lascia passare** la skill.
- Output solo ASCII (PowerShell 5.1 e codifiche).

## Il gate (deciso dal CTO: deterministico, fatto da Claude Code)
Verificato sul Mac con la sonda:
- Una skill invocata dal modello passa da **`PreToolUse`** con `tool_name: "Skill"` e `tool_input: {"skill": "<nome>"}`; **exit 2 la blocca** e Claude vede il motivo.
- Uno slash command digitato dall'utente **non** passa da `PreToolUse`: scatta **`UserPromptExpansion`** con `command_name` e `expansion_type: "slash_command"`; **exit 2 blocca** l'espansione e l'utente vede il motivo.

Quindi tre hook, tutti `-Mode Gate` tranne il primo:
- `SessionStart`, matcher `startup` → `-Mode Hook` (avviso anticipato).
- `PreToolUse`, matcher `Skill|Agent` → blocca le skill del metodo e i subagenti del metodo (il revisore di `laravel-method` parte dal tool Agent, non da `Skill`; nome del campo del tipo di subagente da confermare con la sonda).
- `UserPromptExpansion`, matcher sul **nome del command** (le docs dicono che il matcher è il nome) → blocca i command del metodo; per gli altri command PowerShell non parte nemmeno.

**Cosa è "del metodo"**: lista di prefissi in `requirements.json`, valore iniziale solo `enesi-method:`. `laravel-method` sparisce (decisione del CTO): le sue skill (TDD, verifica pre-merge, sicurezza) e il revisore verranno riscritti dentro `enesi-method`, **validi per ogni architettura**, in un progetto separato. Finché quel progetto non arriva, il gate non ha nulla da proteggere oltre al plugin stesso. **Esente**: `enesi-method:check`, altrimenti chi non è a norma non potrebbe nemmeno vedere cosa gli manca.

**Costo**: `PreToolUse` vede solo il nome del tool, quindi PowerShell parte a **ogni** skill e **ogni** subagente (non solo quelli del metodo) e lo script esce 0 subito se non sono del metodo. Avvio di `pwsh` misurato sul Mac: ~0,13 s, più ~0,7 s di `claude plugin list --json` solo per le chiamate del metodo. Su Windows da misurare.

**Errori e anti-goal**: per non bloccare tutto per un bug dello script:
- input dell'hook illeggibile, o chiamata non riconosciuta come del metodo → **exit 0** con avviso su stderr (fail-open sul parsing);
- chiamata riconosciuta come del metodo e poi qualsiasi errore nel controllo → **exit 2** (fail-closed).

**Limite residuo**: se PowerShell non parte o l'execution policy blocca il `.ps1`, l'hook fallisce in modo non bloccante e il metodo **passa** (fail-open). È il punto principale da sondare sulla VM. Invocazione dell'hook da provare: comando PowerShell inline che lancia `& "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Gate`; se la policy lo blocca, `powershell -NoProfile -ExecutionPolicy Bypass -File ...` come processo figlio.

**Command manuale `/enesi-method:check`** (passa dal tool shell di Claude):
- Windows: `powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Check`
- Mac: `pwsh -NoProfile -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Check`
- `${CLAUDE_PLUGIN_ROOT}` va scritto inline nel corpo del command (viene sostituito lì, non è una variabile del tool shell), come fa `seo-plugin`.

## Consigliati (non bloccanti, scelti dal CTO)
Ponytail, RTK, Caveman, Superpowers: risparmio token e qualità del lavoro.
- Lista `recommended` in `requirements.json`, separata dai requisiti: per ognuno controllo di presenza, motivo in una riga, comando di installazione per OS.
- **Mai bloccanti**: il gate li ignora.
- Compaiono **solo in `/enesi-method:check`** (`-Mode Check`), non nell'avviso di `SessionStart`, per non diventare rumore.
- Ogni voce va verificata su Windows prima di consigliarla (sulla VM); una voce senza supporto Windows si mostra solo su Mac.
- Si suggeriscono solo installazioni via plugin manager, `winget` o `brew`: **mai** `curl | bash` o `irm | iex`.
- Il plugin si cerca per **nome**, con qualsiasi marketplace (`<nome>@*`), perché lo stesso plugin può arrivare da marketplace diversi.

| Voce | Fonte | Windows nativo (da fonte, non provato) | Installazione | Rilevamento |
|---|---|---|---|---|
| Ponytail | github.com/DietrichGebert/ponytail | Sì; gli hook sono script Node: senza `node` nel PATH le skill vanno ma ogni hook stampa un errore | `claude plugin marketplace add DietrichGebert/ponytail` + `claude plugin install ponytail@ponytail` | `ponytail@*` abilitato; avviso se manca `node` |
| RTK | github.com/rtk-ai/rtk | Sì ("works fully on native Windows", release `windows-msvc`) | Win `winget install rtk-ai.rtk`, Mac `brew install rtk`; poi `rtk init -g` e riavvio di Claude Code | `rtk gain` esce 0 (`rtk --version` non basta: esiste un altro `rtk` su crates.io) |
| Caveman | github.com/JuliusBrussee/caveman | Sì (dichiarato), richiede Node 22.13+ | `claude plugin marketplace add JuliusBrussee/caveman` + `claude plugin install caveman@caveman` | `caveman@*` abilitato **oppure** `<home>/.claude/skills/caveman/SKILL.md` (installazione come skill, come sul Mac del CTO) |
| Superpowers | github.com/obra/superpowers | Dubbio: l'hook `SessionStart` passa da un wrapper `run-hook.cmd` cmd/bash, probabilmente serve Git Bash | `claude plugin install superpowers@claude-plugins-official` (id del marketplace da confermare: sul Mac è `superpowers@anthropic-plugin-directory`) | `superpowers@*` abilitato |

Da verificare sulla VM: Superpowers senza Git Bash, Ponytail e Caveman senza Node, id del marketplace di Superpowers.

## Non-goals / anti-goals
- Niente installazione automatica (si mostrano i comandi).
- Niente `managed-settings.json` / distribuzione IT (strada C, dopo).
- Niente controlli specifici Laravel, né altre fasi del metodo.
- Anti-goal: bloccare tutta la sessione. Il blocco vale solo per `enesi-method:*`.

## Approcci considerati
- A. Solo command manuale: nessuna garanzia. Scartato.
- **B. Script + hook + command (scelto dal CTO)**, con il blocco fatto da hook `PreToolUse` + `UserPromptExpansion` (scelto dal CTO dopo la revisione, al posto del "contratto" eseguito dal modello).
- C. B + configurazione gestita: l'unica vicina a una vera certificazione, ma è lavoro IT. Rimandato.

## Modello di minaccia (accettato dal CTO)
Autocertificazione: protegge da dimenticanze, non da chi vuole aggirarla (si fida di `claude` nel PATH e del suo output). Chi pubblica sul marketplace esegue codice su ogni macchina a ogni sessione: misura aggiuntiva **branch protection** su `main` di `enesisrl/claude-skills` (push solo via PR approvata). È un'impostazione GitHub che fa il CTO, fuori dal codice del plugin.

## Sonda sul Mac con un plugin di prova (prima della VM)
Le sonde fatte finora usavano `.claude/settings.json` di progetto e una skill senza namespace. Ripetere con un plugin usa-e-getta caricato con `claude --plugin-dir <cartella>` (niente installato nella config del CTO) per confermare: `hooks/hooks.json` accetta `"shell": "powershell"`; `${CLAUDE_PLUGIN_ROOT}` viene espanso nel comando PowerShell inline; le stringhe esatte con namespace in `tool_input.skill` e `command_name`; il matcher di `UserPromptExpansion` sui nomi con namespace; `tool_name` e campo del tipo per i subagenti; quale voce rimuove `claude plugin uninstall --scope local`.

## Sonde sulla VM Windows (dopo la sonda Mac, nessun codice prima)
La VM va tenuta **pulita** (solo installer nativo, senza Node né Git).
1. `claude plugin marketplace add` di questo repo funziona senza Git? Se no, Git è di fatto presente ovunque serva il plugin.
2. Hook con `"shell": "powershell"`: quale PowerShell gira, e se la execution policy di default blocca il `.ps1` (vedi limite residuo).
3. Ripetere le sonde Mac (`PreToolUse` su `Skill`/`Agent` con exit 2, `UserPromptExpansion` con exit 2, `CLAUDE_PROJECT_DIR`): stessi campi e stesso comportamento?
4. Tempo di `claude plugin list --json` (Mac: ~0,7 s) e come si lancia `claude` da PowerShell.
5. Seconda passata con Claude Code installato via **npm**: `claude` può risolvere in uno shim `.ps1` bloccato dalla stessa policy.
6. Se 2 o 3 falliscono: prima la forma exec (`"command": "powershell.exe"`), poi **si riapre la scelta del runtime**. Nota: la forma exec non è cross-OS (un solo `hooks.json` non può nominare `powershell.exe` e `pwsh`).

## Test dello script (sulla VM e sul Mac, prima del rilascio)
Tutto a norma; ciascuno dei tre requisiti mancante; plugin installato ma disabilitato nel progetto; una voce sotto la versione minima tra altre a norma; versione non leggibile; `claude` assente o output non JSON; `-Mode Gate` su skill non del metodo (exit 0 immediato) e del metodo (exit 2); `enesi-method:check` mai bloccato; input dell'hook illeggibile (exit 0 con avviso); eccezione interna su una chiamata del metodo (exit 2); drift graphify (solo avviso).

## Altre decisioni mie (da confermare)
- Plugin in `enesi-method-plugin/`, nome `enesi-method`, registrato in `marketplace.json`, struttura come `laravel-method-plugin` (`.claude-plugin/plugin.json`).
- Soglie in `requirements.json`: egm >= 0.2.0, claude-code-setup >= 1.0.0, graphify qualsiasi.
- **Drift graphify** (qui CLI 0.9.105 vs skill 0.9.130, avviso che graphify scrive su stderr con exit 0): solo **avviso**, con `uv tool upgrade graphifyy`; mai suggerire `graphify install` (farebbe downgrade della skill).
- Python non controllato: basta che `graphify --version` funzioni.
- `.gitattributes` per i `.ps1`: da decidere col test sulla VM.

## Lasciato al realizzatore
Formato esatto dell'output, testo del README.
