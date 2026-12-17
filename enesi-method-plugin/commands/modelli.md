---
description: Imposta in locale i modelli per ruolo (orchestratore, advisor, sviluppatori, esploratori) per questo progetto.
---

# Modelli per ruolo

Imposta i modelli per ruolo solo in locale, per questo progetto. Lavora nella root del progetto. Valori ammessi: alias `opus`, `sonnet`, `haiku`, `fable` (o un ID completo). Per i file usa gli strumenti Read, Edit e Write (funzionano su Mac e Windows); le scritture chiedono conferma.

## 1. Stato attuale

Leggi, se esistono, `.claude/settings.local.json` e `.claude/agents/Explore.md`. Mostra i valori attuali: `model`, `advisorModel`, `env.CLAUDE_CODE_SUBAGENT_MODEL` e il `model` di Explore. Se `settings.local.json` non è JSON valido, non toccarlo: dillo e fermati.

## 2. Scelte

Con AskUserQuestion fai una domanda per ruolo (puoi raggrupparne fino a 4 in una chiamata). La prima opzione è la proposta:

- **Orchestratore** (la sessione principale): `opus`, poi `sonnet`, `fable`.
- **Advisor**: `fable`, poi `opus`, poi nessuno. Avvisa che Fable richiede accesso e, su alcuni piani, un consenso una tantum con `/model fable`; senza accesso l'advisor resta spento (scegli "nessuno"), non è un errore.
- **Sviluppatori** (i subagenti senza modello proprio): `sonnet`, poi `opus`, `haiku`.
- **Esploratori** (Explore): `haiku`, poi `sonnet`, poi "integrato" (nessun `Explore.md`: resta l'Explore di Claude Code, che su abbonamento usa Opus).

I revisori di questo plugin ereditano l'orchestratore: non si chiede.

## 3. Scrittura

Mostra cosa scriverai e, dopo un sì:

- `.claude/settings.local.json` (crea il file e `.claude/` se mancano): fai il merge delle sole chiavi `model`, `advisorModel` e `env.CLAUDE_CODE_SUBAGENT_MODEL`, conservando tutte le altre (permessi, altre voci di `env`, ecc.). Con "nessuno" per l'advisor togli la chiave `advisorModel`.
- `.claude/agents/Explore.md`, con questo frontmatter e un corpo breve (sola lettura, risposte concise con percorsi, niente modifiche):

```
---
name: Explore
description: Ricerca in sola lettura nel codice: trova file, simboli e collegamenti e riporta percorsi file:riga.
tools: Read, Grep, Glob
model: <scelta>
---
```

Prima di scrivere `Explore.md` lancia `git ls-files --error-unmatch .claude/agents/Explore.md`: se il file è tracciato da git, non sovrascriverlo, di' che è del team e fermati per questo ruolo. Se esiste e la sua `description` è diversa da questa (non l'ha scritto questo command), chiedi prima di sovrascriverlo. Con "integrato" non scriverlo; se esiste ed è di questo command, proponi di cancellarlo.

## 4. Esclusione da git

Per ciascuno dei due file lancia `git check-ignore -q <percorso>`. Se non è ignorato, proponi di aggiungerlo al file di esclusione locale, il cui percorso dà `git rev-parse --git-path info/exclude` (vale anche nei worktree e nei submodule; locale: non tocca il `.gitignore` del team). Se la scrittura in `.git/` non è permessa, mostra la riga da aggiungere a mano. Se il progetto non è un repository git, salta.

## 5. Avvertenze

Di' che le impostazioni valgono dalla **prossima sessione** e che `/model` durante la sessione vince sempre. Gli agenti di altri plugin con un modello proprio (EGM, master-reviewer) lo tengono. I due file sono locali: non vanno committati.
