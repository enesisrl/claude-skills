# Guida al metodo Enesi

Come si lavora ogni giorno con `enesi-method`. Per installarlo vedi [installazione.md](installazione.md); i dettagli tecnici sono nel [README](../README.md).

## Il flusso in breve

```
una volta per progetto     /enesi-method:onboarding
per ogni lavoro            /enesi-method:progetta  →  piano approvato nella cartella dei piani
                           implementazione (libera; consigliato TDD con enesi-method:tdd)
prima del push             /enesi-method:consegna  →  verifica, revisione, ticket
```

Il metodo **non committa e non fa push**: quelli restano a te. Ogni scrittura (file di configurazione, piano, tracker) te la propone e la fa solo dopo il tuo sì.

## 1. Onboarding del progetto (una volta)

Apri Claude Code nella **cartella principale del progetto** e lancia:

```
/enesi-method:onboarding
```

Cosa fa, chiedendo conferma a ogni passo:

1. riconosce il tipo di sito (Master Laravel, Laravel, Master legacy, altro) e la versione;
2. sui Master controlla il plugin Master;
3. crea o completa il `CLAUDE.md` del progetto;
4. sui progetti Laravel recenti installa e configura **Laravel Boost**;
5. scrive il **profilo** `.enesi/progetto.json` con i comandi di verifica (test, format, analisi statica, build, audit) e lo approva su questa macchina;
6. collega, se vuoi, il **tracker**: Jira, Trello, GitHub o Nextcloud Deck, con le colonne di "inizio lavoro" e "consegnato";
7. lancia **Claude Code Setup** (`/claude-code-setup:claude-automation-recommender`): analizza il progetto e propone automazioni utili per Claude Code (hook, subagenti, skill, server MCP). Le proposte sono solo suggerimenti: le applichi tu, una per una, se ti servono.

Alla fine ti dice quali file committare (profilo, `CLAUDE.md`, `.gitignore` e quelli di Boost). Il profilo è condiviso con il team; le credenziali no.

**Claude Code Setup in un secondo momento.** Puoi rilanciare `/claude-code-setup:claude-automation-recommender` quando il progetto cambia (nuovi strumenti, nuovi flussi di lavoro) per avere proposte aggiornate.

**Progetto clonato da un collega?** Rilancia `/enesi-method:onboarding` e scegli *configura questa macchina*: controlla PHP, dipendenze e tracker e riapprova il profilo così com'è. Va fatto anche quando un collega cambia il profilo: finché non lo riapprovi, la consegna non esegue i suoi comandi (è una protezione: chiunque faccia push potrebbe cambiarli).

## 2. Progettare prima di scrivere codice

```
/enesi-method:progetta aggiungi l'esportazione CSV degli ordini
```

`progetta` fa da regia sopra **EGM**: non scrive il piano al posto tuo, ti guida.

1. **Ticket**: se il progetto ha un tracker ti chiede il ticket e propone di spostarlo nella colonna "in lavorazione".
2. **Taglia** del lavoro, proposta da Claude e confermata da te:
   - **piccolo** (domanda, fix, ritocco) → `/egm:egm-lite`
   - **medio** (modifica, funzionalità) → `/egm:egm-brainstorm`, `/egm:egm-draft`, `/egm:egm-review-loop`
   - **progetto** (lavoro intero o più componenti) → `/egm:egm`, chiuso da `/egm:egm-review-loop`
3. Ti dice **quale comando EGM digitare**: copialo così com'è, compresa la frase finale `EGM artifact directory: .enesi/tmp/egm` (tiene le bozze fuori da git). Le skill EGM le avvii tu: Claude non può lanciarle.
4. Finito ogni passo EGM, **rilancia `/enesi-method:progetta`**: riparte da dove eri, anche in una sessione nuova.
5. Quando la revisione EGM approva il piano (per i lavori piccoli: la checklist con `Verified [✅ LGTM]`; per gli altri: il loop di revisione "converged"), `progetta` lo salva nella cartella dei piani del profilo (`plans_dir`, default `docs/piani/`), come `AAAA-MM-GG-<argomento>.md`.

Sui **Master** dove la root del repository è la web root del sito (app in `private/`) i piani stanno in `private/docs/piani/` (sui `master-legacy` senza `private/` in `.enesi/piani/`), e `.enesi/.htaccess` impedisce al web di servire `.enesi/`: li propone l'onboarding (con nginx la cartella va esclusa nella configurazione del server).

**Committa tu il piano**, anche insieme al primo commit del lavoro. Con EGM-lite non digitare `exec` finché il piano non è salvato.

## 3. Implementare

Libero: usa il metodo che preferisci. Il metodo consiglia di partire dal piano e lavorare **test-first**. Se il profilo ha un comando di test, Claude ti propone la skill `enesi-method:tdd` (rosso, verde, refactor, un test per ogni comportamento del piano). Sui progetti senza test (per esempio i Master legacy) il TDD non si applica.

**Nei messaggi di commit metti il riferimento del ticket**, nel formato del tracker:

| Tracker | Formato |
|---|---|
| Jira | `PROJ-123` |
| GitHub | `#12` oppure `owner/repo#12` |
| Trello | link della card (`https://trello.com/c/...`) |
| Deck | link della card (`https://<nextcloud>/apps/deck/board/<n>/card/<n>`) |

Per Jira la sigla deve essere quella del progetto collegato nel profilo; per Deck il link deve partire dall'indirizzo Nextcloud del profilo. La consegna lo usa per trovare il ticket e il piano.

## 4. Consegnare (prima del push)

Con il lavoro **committato** (working tree pulito):

```
/enesi-method:consegna
```

1. **Controlli iniziali**: profilo approvato, branch, commit da consegnare (quelli non ancora su nessun remote), piani collegati.
2. **Verifica**: lancia uno per uno i comandi del profilo (test, format, static, build, audit). Un controllo obbligatorio fallito ferma la consegna.
3. **Revisione** a contesto pulito: un revisore legge i diff, il piano e la checklist del tuo stack e risponde *approvabile* o *da correggere*, con i problemi per gravità e `file:riga`. Ti dice anche se **serve un collega** (sicurezza, pagamenti, dati personali, migrazioni, modifiche ampie). Sui Master lavora in parallelo anche il revisore delle convenzioni Master.
4. **Tracker**: propone il commento sul ticket (riassunto ed esiti, senza dettagli né nomi) e lo spostamento in "consegnato". Esegue solo dopo il tuo sì.
5. **Riepilogo** e, se è tutto a posto, **"puoi fare il push"**.

**Forzare un blocco** (falso positivo, audit senza rete…): si può, con conferma esplicita e un motivo. La forzatura compare nel riepilogo e nel commento sul ticket.

## Domande frequenti

**Un command `enesi-method` è bloccato.** I requisiti della macchina non sono a posto: lancia `/enesi-method:check` e segui i comandi che mostra.

**La consegna dice "profile not approved on this machine".** Il profilo è nuovo o è cambiato: `/enesi-method:onboarding` → *configura questa macchina*.

**La consegna avvisa "no plan found".** Non ha trovato un piano nella cartella dei piani (`docs/piani/`, o `plans_dir` del profilo) toccato dai commit o con lo stesso ticket. È solo un avviso; se il piano c'è, indicaglielo.

**"Working tree not clean".** Committa o metti da parte (stash) le modifiche e rilancia. Se dopo la verifica i test hanno lasciato file nuovi, la consegna li mostra e si ferma.

**Dove finiscono i file temporanei?** In `.enesi/tmp/` nel progetto, ignorata da git: bozze EGM in `.enesi/tmp/egm/`, file della consegna in `.enesi/tmp/enesi-consegna-*` (cancellati alla fine).

**Le credenziali del tracker?** Mai nel profilo né nel repository. Jira, Trello e GitHub usano i tuoi accessi (TWG o connettore, connettore Trello, `gh`); Deck usa una password per le app che salvi tu (vedi [installazione.md](installazione.md#6-problemi-frequenti)).

**Posso non usare EGM o il TDD?** Il piano approvato prima del codice è il metodo aziendale; non c'è un blocco tecnico, ma la consegna confronta il codice con il piano e avvisa se manca. L'implementazione invece è libera.
