---
name: tdd
description: >
  Sviluppo guidato dai test (TDD) nel metodo Enesi: ciclo rosso, verde, refactor, partendo dal
  piano approvato nella cartella dei piani del profilo (plans_dir, default docs/piani/) e usando il comando di test del profilo del progetto. Usala
  quando lo sviluppatore chiede di "scrivere i test", fare "TDD", "test di una funzionalità", o
  quando si implementa un piano approvato.
allowed-tools: PowerShell(& "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Verify -Check test), Bash(pwsh -NoProfile -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Verify *)
metadata:
  origin: "Rewritten from ECC skills/laravel-tdd (MIT, affaan-m/ECC) via laravel-method-tdd; see THIRD_PARTY_NOTICES.md"
---

# TDD

Metodo generico per scrivere codice a partire dai test. Le convenzioni del progetto (nomi, classi base, database di test) stanno nel suo `CLAUDE.md`: leggilo prima e vale più di questo testo.

Il metodo lascia libera l'implementazione: questa skill è l'offerta del metodo e si usa quando lo sviluppatore la sceglie. Il metodo consiglia di lavorare guidati dalla specifica (il piano approvato) e poi dai test. Una volta scelta, il ciclo qui sotto vale così com'è.

## Quando si applica

Leggi `.enesi/progetto.json`. Se `verify.test` manca o è `null`, dillo allo sviluppatore e fermati: niente TDD, si segue il piano senza test automatici.

Altrimenti `verify.test` è un oggetto `{ cmd, cwd, required, timeout }`. Non lanciarlo tu così com'è: i segnaposto come `{php}` li risolve solo lo script del plugin, che controlla anche che il profilo sia approvato su questa macchina.

**Suite intera**: sempre tramite lo script, `-Mode Verify -Check test`, dalla root del progetto (`CLAUDE_PROJECT_DIR` se impostata, altrimenti la cartella corrente):

- Mac/Linux (strumento Bash): `cd "<root>" && pwsh -NoProfile -File "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Verify -Check test`. `<root>` va scritto per intero, mai con variabili (`$CLAUDE_PROJECT_DIR`, `$PWD`): con una variabile la regola pre-approvata non vale e Claude Code chiede il permesso.
- Windows (strumento PowerShell): esattamente `& "${CLAUDE_PLUGIN_ROOT}/scripts/check.ps1" -Mode Verify -Check test`, **niente** `powershell -File` annidato e niente `Set-Location` nello stesso comando.

Imposta il `timeout` a 600000; se il `timeout` di `verify.test` nel profilo è > 540, lancia la chiamata con `run_in_background` e attendi l'esito. L'esito è nella riga `check=test status=... exit=...`. Exit 3: profilo non approvato o non valido (o cartella raggiunta tramite un link): **fermati** e rimanda a `/enesi-method:onboarding`.

**Singolo test**, mentre lavori: non lanciare mai un segnaposto letterale come `{php}`. Usa lo strumento che usa la macchina dello sviluppatore: per PHP il percorso in `~/.claude/enesi-method/locale.json` (prima `projects["<root>"].php`, poi `tools.php`), altrimenti `php` dal PATH; se non è chiaro, chiedi. Leggere `locale.json` va bene; non leggere mai `secrets.json`.

## Parti dal piano

Se esiste un piano nella cartella dei piani del profilo (`plans_dir`, default `docs/piani/`), scrivi un test per ogni comportamento che descrive. Un comportamento del piano senza test è un buco.

## Il ciclo

1. **Rosso**: scrivi un test per un comportamento e lancialo. Deve fallire per il motivo giusto (comportamento mancante, non un refuso o una tabella assente).
2. **Verde**: scrivi il codice minimo che lo fa passare e rilancia.
3. **Refactor**: ripulisci a test verdi, rilanciando i test collegati a ogni modifica.

Mentre lavori lancia il singolo test (per esempio `<php> artisan test --filter=...`, con lo strumento scelto come sopra). Prima di chiudere lancia l'intera suite tramite lo script (`-Mode Verify -Check test`, sopra).

## Cosa testare

- Test sull'interfaccia pubblica, non sui metodi privati; non testare il framework.
- Un comportamento per test, con un nome che lo dice.
- Prima autorizzazioni e casi limite, poi le varianti del percorso felice.
- Fake ai confini (HTTP, posta, code, file) e verifica anche il ramo di errore, non solo il successo.
- Test indipendenti: nessun ordine, nessuno stato residuo condiviso.
- Niente obiettivi di copertura: vale un test che protegge un comportamento, non una riga eseguita.

## Allegati per stack

Il tipo di sito è nel profilo (`stack`). Leggi dalla cartella di questa skill:

- `laravel`: `references/laravel.md`
- `master-laravel`: `references/laravel.md` e `references/master-laravel.md`
- altri stack: solo il metodo di questo testo.

## Report finale

Di' quali test hai aggiunto, che li hai visti fallire prima del codice e l'esito dell'intera suite.
