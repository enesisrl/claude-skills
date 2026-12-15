---
description: Verifica i requisiti Enesi dello sviluppatore (EGM, Graphify, claude-code-setup) e mostra cosa manca, più i plugin consigliati.
---

# Verifica requisiti enesi-method

Lancia il controllo. Su Windows usa lo strumento PowerShell con il comando qui sotto, così com'è (niente `powershell -File` annidato: lo strumento lo rifiuta); su Mac/Linux lo strumento Bash con il comando `pwsh`.

Windows:

```
& "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Check
```

Mac:

```
pwsh -NoProfile -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Check
```

Riporta all'utente l'output così com'è, senza riassumerlo. Se manca qualcosa, l'output contiene i comandi di installazione: mostrali, **non eseguirli**. Li lancia l'utente.
