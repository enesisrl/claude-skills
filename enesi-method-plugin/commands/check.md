---
description: Verifica i requisiti Enesi dello sviluppatore (EGM, Graphify, claude-code-setup) e mostra cosa manca, più i plugin consigliati.
---

# Verifica requisiti enesi-method

Lancia il controllo con il tool shell. Su Windows usa il comando PowerShell qui sotto, altrimenti (Mac/Linux) usa il comando `pwsh`.

Windows:

```
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Check
```

Mac:

```
pwsh -NoProfile -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Check
```

Riporta all'utente l'output così com'è, senza riassumerlo. Se manca qualcosa, l'output contiene i comandi di installazione: mostrali, **non eseguirli**. Li lancia l'utente.
