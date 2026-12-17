# Guida al metodo Enesi

Come si lavora ogni giorno con `enesi-method`. Per installarlo vedi [installazione.md](installazione.md); i dettagli tecnici sono nel [README](../README.md).

## Il flusso in breve

```
una volta per macchina     /enesi-method:check       →  requisiti a posto (vedi installazione.md)
una volta per progetto     /enesi-method:onboarding  →  profilo, CLAUDE.md, tracker, modelli
quando vuoi                /enesi-method:modelli     →  modelli per ruolo, solo in locale
per ogni lavoro            /enesi-method:progetta    →  piano approvato nella cartella dei piani
                           implementazione (libera; consigliato TDD con enesi-method:tdd)
prima del push             /enesi-method:consegna    →  verifica, revisione, ticket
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
7. ti propone di scegliere i **modelli** per ruolo (vedi sotto): è una scelta solo tua, su questa macchina, e puoi saltarla;
8. genera il **grafo Graphify** del codice (`graphify update .`, senza costi) e lo collega a Claude: il grafo e gli hook restano solo sulla tua macchina, in `CLAUDE.md` va una sezione che dice a Claude di usarlo;
9. lancia **Claude Code Setup** (`/claude-code-setup:claude-automation-recommender`): analizza il progetto, ti mostra le automazioni utili per Claude Code (hook, subagenti, skill, server MCP) e ti chiede quali applicare. Applica solo quelle che scegli, una per una, con la tua conferma.

Alla fine ti dice quali file committare (profilo, `CLAUDE.md`, `.gitignore` e quelli di Boost). Il profilo è condiviso con il team; le credenziali no.

**Modelli in un secondo momento.** Puoi lanciare `/enesi-method:modelli` quando vuoi: ti chiede, un ruolo alla volta, quale modello usare per la sessione principale, per il consulente (advisor), per chi sviluppa e per chi esplora il codice, e salva le scelte solo in locale (file `.claude/settings.local.json` e `.claude/agents/Explore.md`, che non vanno committati). Valgono dalla prossima sessione. L'advisor con Fable richiede l'accesso a Fable: se non ce l'hai, scegli "nessuno" e va bene così.

**Claude Code Setup in un secondo momento.** Puoi rilanciare `/claude-code-setup:claude-automation-recommender` quando il progetto cambia (nuovi strumenti, nuovi flussi di lavoro) per avere proposte aggiornate.

**Progetto clonato da un collega?** Rilancia `/enesi-method:onboarding` e scegli *configura questa macchina*: controlla PHP, dipendenze e tracker, rifà il grafo Graphify e i suoi hook (sono per macchina) e riapprova il profilo così com'è. Va fatto anche quando un collega cambia il profilo: finché non lo riapprovi, la consegna non esegue i suoi comandi (è una protezione: chiunque faccia push potrebbe cambiarli).

## 2. Progettare prima di scrivere codice

```
/enesi-method:progetta aggiungi l'esportazione CSV degli ordini
```

`progetta` ti guida fino a un piano approvato. Il percorso dipende dalla taglia:

1. **Ticket**: se il progetto ha un tracker ti chiede il ticket e propone di spostarlo nella colonna "in lavorazione".
2. **Taglia** del lavoro, proposta da Claude e confermata da te:
   - **piccolo** (domanda, fix, ritocco) e **medio** (modifica, funzionalità) → **piano leggero**;
   - **progetto** (lavoro intero o più componenti) → **EGM**.
3. **Piano leggero** (piccolo e medio): Claude legge il codice, ti fa poche domande solo sulle scelte aperte (al massimo 3 o 4) e scrive una bozza del piano in `.enesi/tmp/egm/piano_bozza.md` (una cartella ignorata da git, per questo non ti chiede conferma; se `.enesi/tmp/.gitignore` manca o è sbagliato, te lo chiede prima). Poi un **revisore a contesto pulito** la legge e dice cosa non va; Claude la corregge e ti mostra cosa ha cambiato. È un giro solo, salvo che tu ne chieda un altro. Se sei d'accordo, approvi.
4. **Progetto con EGM**: ti dice **quale comando digitare**, uno alla volta: `/egm:egm brainstorm <descrizione>`, poi `/egm:egm-draft`, poi `/egm:egm-review-loop` per **un solo giro** di revisione. Copiali così come sono, compresa la frase finale `EGM artifact directory: .enesi/tmp/egm` (tiene le bozze fuori da git): le skill EGM le avvii tu, Claude non può lanciarle. Finito ogni passo, **rilancia `/enesi-method:progetta`**: riparte da dove eri, anche in una sessione nuova. Il piano è approvato quando le correzioni del primo giro sono applicate; se restano problemi gravi non corretti, li vedi e il piano si salva solo se li accetti tu in modo esplicito.
5. **Salvataggio**: `progetta` salva il piano nella cartella dei piani del profilo (`plans_dir`, default `docs/piani/`), come `AAAA-MM-GG-<argomento>.md`, e ti propone di svuotare le bozze.

Se interrompi il lavoro, rilancia `/enesi-method:progetta` anche in una sessione nuova: guarda le bozze presenti e riprende dalla revisione (percorso leggero) o dal comando EGM giusto.

Sui **Master** dove la root del repository è la web root del sito (app in `private/`) i piani stanno in `private/docs/piani/` (sui `master-legacy` senza `private/` in `.enesi/piani/`), e `.enesi/.htaccess` impedisce al web di servire `.enesi/`: li propone l'onboarding (con nginx la cartella va esclusa nella configurazione del server).

**Committa tu il piano**, anche insieme al primo commit del lavoro.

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

**Posso non usare EGM?** Sì per i lavori piccoli e medi: il percorso leggero non usa EGM, a meno che tu non lo chieda per un lavoro medio. EGM serve per i progetti.

**Posso non usare il piano o il TDD?** Il piano approvato prima del codice è il metodo aziendale; non c'è un blocco tecnico, ma la consegna confronta il codice con il piano e avvisa se manca. L'implementazione invece è libera.
