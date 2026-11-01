# laravel-method — Claude Code Plugin

Metodo di lavoro generico per progetti Laravel: tre skill e un revisore in sola lettura. Non contiene convenzioni di un progetto specifico: quelle restano nel `CLAUDE.md` del progetto, che ha sempre la precedenza.

## Cosa contiene

| Componente | Tipo | Cosa fa |
|---|---|---|
| `laravel-method-tdd` | Skill | Ciclo red-green-refactor, unit vs feature, factory e state, fake (Http, Mail, Queue, Notification, Storage, Event), test di autorizzazione. PHPUnit di default, Pest solo se già configurato. Se c'è Laravel Boost rimanda alla sua skill `pest-testing`. |
| `laravel-method-verify` | Skill | Verifica pre-merge a fasi: ambiente, Composer, Pint, PHPStan/Psalm, test, `composer audit`, migrazioni (`--pretend`), readiness, scheduler e queue. Ambiente e Composer fermano tutto. Chiude con una tabella di esito. Non usa `optimize:clear`. |
| `laravel-method-security` | Skill | Checklist di sicurezza per lo scheletro Laravel 11+: mass assignment, SQL raw, XSS Blade, CSRF, upload, rate limit, sessione, segreti, dipendenze, autorizzazione. |
| `laravel-method-reviewer` | Agente | Revisore PHP/Laravel con soli `Read`, `Grep`, `Glob` (modello `opus`). Riceve diff o elenco file e gli esiti dei controlli; non esegue nulla. |

Nessun hook. Nessuna soglia di coverage.

## Installazione

```bash
claude plugin marketplace add https://github.com/enesisrl/claude-skills
claude plugin install laravel-method@enesi-claude-skills
```

## Uso

Le skill si attivano in base a cosa chiedi (test, verifica prima del merge, controllo di sicurezza). Per il revisore, passagli il diff o i file e, se li hai, gli esiti di Pint, PHPStan e test:

> "Usa laravel-method-reviewer su queste modifiche: `git diff main` è qui sotto, Pint e PHPStan sono passati, i test sono verdi."

Senza i risultati dei controlli, il revisore giudica solo il codice e lo dichiara.

## Aggiornamento

```bash
claude plugin update laravel-method
```

## Struttura

```
laravel-method-plugin/
  .claude-plugin/plugin.json
  skills/
    laravel-method-tdd/SKILL.md
    laravel-method-verify/SKILL.md
    laravel-method-security/SKILL.md
  agents/laravel-method-reviewer.md
  THIRD_PARTY_NOTICES.md
```

## Fonti e licenze

Il testo è riscritto e condensato a partire da progetti MIT (ECC e agency-agents). Le licenze integrali e l'elenco di cosa deriva da cosa sono in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).
