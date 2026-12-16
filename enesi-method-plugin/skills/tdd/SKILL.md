---
name: tdd
description: >
  Sviluppo guidato dai test (TDD) nel metodo Enesi: ciclo rosso, verde, refactor, partendo dal
  piano approvato in docs/piani/ e usando il comando di test del profilo del progetto. Usala
  quando lo sviluppatore chiede di "scrivere i test", fare "TDD", "test di una funzionalità", o
  quando si implementa un piano approvato.
metadata:
  origin: "Rewritten from ECC skills/laravel-tdd (MIT, affaan-m/ECC) via laravel-method-tdd; see THIRD_PARTY_NOTICES.md"
---

# TDD

Metodo generico per scrivere codice a partire dai test. Le convenzioni del progetto (nomi, classi base, database di test) stanno nel suo `CLAUDE.md`: leggilo prima e vale più di questo testo.

Il metodo lascia libera l'implementazione: questa skill è l'offerta del metodo e si usa quando lo sviluppatore la sceglie. Il metodo consiglia di lavorare guidati dalla specifica (il piano approvato) e poi dai test. Una volta scelta, il ciclo qui sotto vale così com'è.

## Quando si applica

Leggi `.enesi/progetto.json`. Se `verify.test` manca o è `null`, dillo allo sviluppatore e fermati: niente TDD, si segue il piano senza test automatici.

Altrimenti `verify.test` è un oggetto `{ cmd, cwd, required, timeout }`. Leggi `cmd` e `cwd` dal profilo, non indovinarli: i segnaposto come `{php}` li risolve lo script del plugin.

## Parti dal piano

Se esiste un piano in `docs/piani/`, scrivi un test per ogni comportamento che descrive. Un comportamento del piano senza test è un buco.

## Il ciclo

1. **Rosso**: scrivi un test per un comportamento e lancialo. Deve fallire per il motivo giusto (comportamento mancante, non un refuso o una tabella assente).
2. **Verde**: scrivi il codice minimo che lo fa passare e rilancia.
3. **Refactor**: ripulisci a test verdi, rilanciando i test collegati a ogni modifica.

Mentre lavori lancia il singolo test, con lo stesso strumento che usa il profilo (per esempio `php artisan test --filter=...`). Prima di chiudere lancia l'intera suite con il comando `verify.test` del profilo, dal suo `cwd`.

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
