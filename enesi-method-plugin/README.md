# enesi-method — Claude Code Plugin

Metodo di lavoro Enesi, fase 1: **verifica dei requisiti dello sviluppatore**. Un controllo deterministico (script PowerShell) dice se la macchina è a norma e Claude Code, non il modello, blocca le skill, i command e i subagenti `enesi-method:*` finché non lo è.

## Requisiti obbligatori

| Requisito | Come si controlla |
|---|---|
| **EGM** (`egm@egm`, google/elephant-goldfish-model), versione >= 0.2.0 | `claude plugin list --json`: abilitato, tutte le copie >= versione minima |
| **claude-code-setup** (`claude-code-setup@claude-plugins-official`), >= 1.0.0 | come sopra |
| **Graphify**: CLI `graphify` nel PATH (pacchetto PyPI `graphifyy`) e skill in `~/.claude/skills/graphify/SKILL.md` | `graphify --version` e presenza della skill. Un disallineamento di versione tra CLI e skill è solo un avviso (`uv tool upgrade graphifyy`) |

Le soglie e i comandi di installazione sono in `requirements.json`.

## Prerequisiti della macchina

- **Windows**: **Git for Windows** (di fatto necessario: senza `git` il comando `claude plugin marketplace add` fallisce, quindi nessun plugin si installa da GitHub). PowerShell 5.1 è già presente. Se Claude Code è installato con l'installer nativo, `%USERPROFILE%\.local\bin` non viene aggiunto al PATH: lo script lo gestisce, ma per usare `claude` dal terminale va aggiunto.
- **Mac**: `pwsh` (`brew install powershell`).

## Installazione

```bash
claude plugin marketplace add https://github.com/enesisrl/claude-skills
claude plugin install enesi-method@enesi-claude-skills
```

## Uso

```
/enesi-method:check
```

Elenca ciò che manca con i comandi di installazione per il tuo OS (non li esegue: li lanci tu) e, in fondo, i plugin **consigliati** (Ponytail, RTK, Caveman, Superpowers). I consigliati compaiono solo qui e non bloccano mai nulla.

## Cosa blocca e cosa no

Tre hook, tutti con `"shell": "powershell"`:

| Evento | Matcher | Modalità | Effetto |
|---|---|---|---|
| `SessionStart` | `startup` | `Hook` | Se non a norma, avviso a Claude (mostra i comandi, non eseguirli). Esce sempre 0. |
| `PreToolUse` | `Skill\|Agent` | `Gate` | Blocca (exit 2) le skill e i subagenti `enesi-method:*` se non a norma. |
| `UserPromptExpansion` | `^enesi-method:` | `Gate` | Blocca (exit 2) gli slash command `enesi-method:*` se non a norma. |

- **Blocca**: solo ciò che ha prefisso `enesi-method:`, e solo finché non sei a norma. Se il controllo stesso va in errore su una chiamata del metodo, blocca (fail-closed).
- **Non blocca**: tutto il resto (altre skill, altri plugin, la sessione), `/enesi-method:check` (esente, altrimenti non vedresti cosa manca) e i plugin consigliati.
- Input dell'hook illeggibile o chiamata non riconosciuta come del metodo: passa, con avviso su stderr (fail-open sul parsing).

## Costo e permessi

- **Costo del gate**: PowerShell parte a ogni chiamata `Skill`/`Agent` (circa 0,3 s su Mac, 0,8-1 s in una VM Windows; circa 1,2 s su Mac e 1,7 s su Windows per le chiamate del metodo, che eseguono anche il controllo completo).
- **Windows**: al primo `/enesi-method:check` Claude Code chiede di approvare il comando PowerShell: scegli "always allow" per quel comando.

## Limiti e modello di minaccia

- **Fail-open se PowerShell non parte**: se PowerShell non si avvia, l'hook fallisce in modo non bloccante e il metodo passa. Con le impostazioni di default l'execution policy non è un problema (Claude Code lancia PowerShell con `-ExecutionPolicy Bypass`).
- **Autocertificazione**: protegge dalle dimenticanze, non da chi vuole aggirarla (si fida di `claude` nel PATH e del suo output).
- **Branch protection**: chi pubblica sul marketplace esegue codice su ogni macchina a ogni sessione. Per questo `main` di `enesisrl/claude-skills` va protetto (push solo via PR approvata). È un'impostazione GitHub a cura del CTO, fuori dal codice del plugin.

## Roadmap

`laravel-method` verrà rimosso e generalizzato dentro `enesi-method`, valido per ogni architettura, in una fase successiva.

## Struttura

```
enesi-method-plugin/
  .claude-plugin/plugin.json
  hooks/hooks.json
  commands/check.md
  scripts/check.ps1, lib.ps1
  requirements.json
  tests/run.ps1
```

Test: `pwsh -NoProfile -File enesi-method-plugin/tests/run.ps1`
