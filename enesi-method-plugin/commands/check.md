---
description: Verifica i requisiti Enesi dello sviluppatore (EGM, Graphify, claude-code-setup) e mostra cosa manca, piu i plugin consigliati.
---

# Verifica requisiti enesi-method

Lancia il controllo con il tool shell, in base al sistema operativo.

Windows:

```
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Check
```

Mac:

```
pwsh -NoProfile -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Check
```

Riporta all'utente l'output cosi com'e, senza riassumerlo. Se manca qualcosa, l'output contiene i comandi di installazione: mostrali, **non eseguirli**. Li lancia l'utente.
