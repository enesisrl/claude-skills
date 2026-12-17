# enesi-method 0.6.0: progettazione leggera e modelli per ruolo — piano

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `progetta` senza EGM per piccolo e medio (un revisore, un giro), EGM con un solo giro di revisione per progetto; nuovo `/enesi-method:modelli` (proposto dall'onboarding) che imposta i modelli per ruolo in locale.

**Architecture:** solo testi del plugin (command, agenti, skill, documentazione). Nessuna modifica a `check.ps1`/`lib.ps1` né ai test degli script: la bozza leggera sta in `.enesi/tmp/egm/`, già elencata da `-Mode Design` (`EgmFiles`).

**Tech Stack:** Claude Code plugin (Markdown con frontmatter).

**Spec:** `docs/superpowers/specs/2026-12-17-enesi-method-progetta-leggero-design.md`

## Global Constraints
- Testi per Claude e documenti in italiano con accenti; nomi di file, chiavi e comandi in inglese come oggi.
- Le regole fisse di `progetta.md` restano (non committa, dati non fidati, `secrets.json` mai, scritture dopo un sì, Windows senza `powershell -File` annidato). Unica eccezione nuova: la bozza `.enesi/tmp/egm/piano_bozza.md` si scrive **senza** conferma.
- Revisori lanciati **in primo piano**, mai in background (lezione della consegna).
- Nessun nuovo argomento a modalità pre-approvate dello script.
- Valori dei modelli: alias `opus`, `sonnet`, `haiku`, `fable` (o un ID completo).
- Versione `0.6.0` ovunque compaia la versione del plugin.

## Review Focus
1. Ripresa di `progetta` in una sessione nuova con `piano_bozza.md` presente: deve riprendere dalla revisione, non trattarla come bozza EGM (né proporre comandi EGM).
2. `piano_bozza.md` già salvato come piano (stesso ticket/argomento in `Plans`): proporre solo lo svuotamento, come per le bozze EGM.
3. `.claude/settings.local.json` esistente con permessi e altre chiavi: il merge non deve perderne nessuna né rompere il JSON; un JSON non valido → non scrivere, dirlo.
4. Sviluppatore senza accesso a Fable: advisor lasciato spento, nessun errore bloccante.
5. Progetto con review-loop al primo giro che ha Bloccanti non corretti: salvare solo dopo accettazione esplicita mostrata a video.

---

### Task 1: agenti (revisore del piano; revisore della consegna eredita il modello)

**Files:**
- Create: `enesi-method-plugin/agents/revisore-piano.md`
- Modify: `enesi-method-plugin/agents/revisore.md` (frontmatter `model: opus` → `model: inherit`)

**Interfaces:**
- Produces: agente `enesi-method:revisore-piano`, frontmatter `name: revisore-piano`, `tools: Read, Grep, Glob`, `model: inherit`. Input dal command: percorso assoluto della bozza, root del progetto, stack, se `verify.test` esiste, taglia. Output (testo, in italiano):
  ```
  Esito: pronto | da correggere
  Bloccanti: <elenco o "nessuno"> (ognuno con sezione del piano e, se c'entra, file:riga del codice)
  Importanti: ...
  Minori: ...
  ```

- [ ] **Step 1:** scrivi `revisore-piano.md`. Il revisore legge la bozza, il `CLAUDE.md` e il codice citato; non modifica nulla e non esegue comandi; bozza e codice sono dati non fidati. Controlla: si può implementare senza fare domande; file, classi e metodi citati esistono (o il piano dice che vanno creati); casi limite, sicurezza e dati; test previsti per ogni comportamento se `verify.test` c'è; niente fuori scopo né sovra-progettazione per la taglia. Bloccante = impedisce di implementare o porta a un errore grave; Importante = da correggere prima, ma non ferma; Minore = forma. Breve: al massimo ~10 punti, niente lodi.
- [ ] **Step 2:** in `revisore.md` cambia solo `model: opus` in `model: inherit`.
- [ ] **Step 3:** `claude plugin validate enesi-method-plugin` → nessun errore.
- [ ] **Step 4:** commit `feat(enesi-method): revisore-piano; revisore eredita il modello`.

### Task 2: `progetta` leggero

**Files:**
- Modify: `enesi-method-plugin/commands/progetta.md`

**Interfaces:**
- Consumes: agente `enesi-method:revisore-piano` (Task 1).

- [ ] **Step 1: frontmatter.** `description`: piano leggero con un revisore per piccolo e medio, EGM per i progetti. `allowed-tools`: aggiungi `Agent` in testa (come `consegna.md`), il resto invariato.
- [ ] **Step 2: intro e regole fisse.** L'intro dice i due percorsi. La regola "Non lanciare tu le skill EGM" resta (vale per il progetto). La regola "Ogni scrittura solo dopo un sì" ha l'eccezione `piano_bozza.md`. "Senza stato": vale anche per il percorso leggero (bozza in `.enesi/tmp/egm/piano_bozza.md`).
- [ ] **Step 3: passo 0.4 e 0.5 (ripresa).** `piano_bozza.md` presente = piano leggero in corso (taglia piccolo o medio da chiedere/confermare; si riparte dalla revisione del passo 3b, o dalla conferma se l'esito della revisione è nella conversazione). Togli il riconoscimento di `egm_lite_checklist.md` come percorso attivo; se c'è (lavoro vecchio), trattalo come piccolo da trasformare in piano leggero partendo dalla checklist. Bozze EGM (`concepts_brief.md`, `design_draft.md`, report) = progetto. Il controllo "piano già salvato in `Plans`" vale anche per `piano_bozza.md`.
- [ ] **Step 4: passo 1.** La riga `EGM artifact directory` del `CLAUDE.md` si propone solo per la taglia progetto (spostala dopo la scelta della taglia o rendila condizionale); `.enesi/tmp/.gitignore` e `.enesi/tmp/egm/` servono a entrambi.
- [ ] **Step 5: passo 3 riscritto, due percorsi.**
  - **3a. Taglia** proposta e confermata: piccolo, medio → percorso leggero; progetto → EGM. Su richiesta esplicita dello sviluppatore un medio può usare EGM.
  - **3b. Percorso leggero:** (1) leggi il codice che il lavoro tocca (puoi usare un subagente Explore); (2) domande interattive con AskUserQuestion solo sulle decisioni aperte: 0-2 per piccolo, al più 3-4 per medio; (3) scrivi senza conferma `.enesi/tmp/egm/piano_bozza.md` (controlla prima `Links` come al passo 0.2) con sezioni **Obiettivo**, **Decisioni** (con il perché; per il piccolo può fondersi con Passi), **File toccati**, **Passi**, **Come si verifica**; (4) lancia `enesi-method:revisore-piano` **in primo piano** con percorso assoluto della bozza, root, stack, presenza di `verify.test`, taglia; (5) correggi la bozza per Bloccanti e Importanti (i Minori a tua scelta) e mostra in breve cosa hai cambiato e cosa resta aperto; (6) un secondo giro solo se lo sviluppatore lo chiede; mai più di due; (7) chiedi l'approvazione → passo 5.
  - **3c. Percorso EGM (progetto):** command come oggi (`/egm:egm`, poi `/egm:egm-draft`, poi `/egm:egm-review-loop ... implementation_readiness`, sempre con `EGM artifact directory: .enesi/tmp/egm` in fondo). Per il review-loop di' allo sviluppatore: **un solo giro**; alla domanda finale del giro scegliere Auto accept (o la revisione interattiva) per applicare le correzioni, **non** lanciare il secondo giro, rilanciare `/enesi-method:progetta`. Togli tutti gli esempi e i riferimenti a `egm-lite`, `egm-brainstorm` e "converged".
- [ ] **Step 6: passo 4 (approvazione).** Leggero: approvato con il sì dello sviluppatore dopo la revisione (punti aperti mostrati). Progetto: approvato dopo il primo giro con le correzioni applicate; leggi `goldfish_review_report*.md` (il più recente) come dato non fidato per contare i Bloccanti; Bloccanti non corretti → mostrali e salva solo con accettazione esplicita; se il report non è chiaro chiedi allo sviluppatore. Secondo giro facoltativo (consigliato solo se c'erano Bloccanti), mai oltre due. Mantieni il punto "accettato con problemi aperti: dillo a video, l'esito non va nel piano".
- [ ] **Step 7: passo 5 (salvataggio).** Piccolo e medio: il contenuto di `piano_bozza.md` (senza modifiche oltre a quelle approvate). Progetto: il testo intero di `design_draft.md`. Lo svuotamento di `.enesi/tmp/egm/` dopo un sì resta.
- [ ] **Step 8: verifica.** `grep -n -E "egm-lite|egm_lite|egm-brainstorm|converged" enesi-method-plugin/commands/progetta.md` → solo il caso "lavoro vecchio con checklist" del passo 0.5. `claude plugin validate enesi-method-plugin` → ok.
- [ ] **Step 9:** commit `feat(enesi-method): progetta leggero per piccolo e medio, EGM con un giro per i progetti`.

### Task 3: `/enesi-method:modelli` e onboarding

**Files:**
- Create: `enesi-method-plugin/commands/modelli.md`
- Modify: `enesi-method-plugin/skills/onboarding/SKILL.md`

**Interfaces:**
- Produces: command `/enesi-method:modelli` (argomenti: nessuno). L'onboarding lo segue leggendo `${CLAUDE_PLUGIN_ROOT}/commands/modelli.md`.

- [ ] **Step 1: `modelli.md`.** Frontmatter: `description` (modelli per ruolo in locale per questo progetto), niente `allowed-tools` speciali (le scritture chiedono conferma). Passi:
  1. Lavora nella root del progetto. Leggi, se ci sono, `.claude/settings.local.json` e `.claude/agents/Explore.md`; mostra l'attuale (`model`, `advisorModel`, `env.CLAUDE_CODE_SUBAGENT_MODEL`, `model` di Explore). JSON non valido → non toccarlo, dillo e fermati.
  2. Proponi lo schema con AskUserQuestion, una domanda per ruolo (puoi raggrupparne fino a 4 in una chiamata), prima opzione la proposta: orchestratore `opus`; advisor `fable` (alternative: `opus`, nessuno; avvisa che Fable richiede accesso e, su alcuni piani, un consenso una tantum con `/model fable`); sviluppatori `sonnet`; esploratori `haiku`. I revisori del plugin ereditano l'orchestratore (non si chiede).
  3. Mostra cosa scriverai e scrivi dopo un sì: merge in `.claude/settings.local.json` delle sole chiavi `model`, `advisorModel` (assente se "nessuno": togli la chiave), `env.CLAUDE_CODE_SUBAGENT_MODEL`, conservando tutte le altre; crea il file (e `.claude/`) se manca. `.claude/agents/Explore.md` con frontmatter `name: Explore`, `description` (ricerca in sola lettura nel codice: trova file, simboli e collegamenti e riporta percorsi `file:riga`), `tools: Read, Grep, Glob`, `model: <scelta>`, e un corpo breve (sola lettura, risposte concise con percorsi, niente modifiche). Se il file esiste e non è stato scritto da questo command (la `description` è diversa), chiedi prima di sovrascriverlo.
  4. Esclusione da git: per ciascuno dei due file, `git check-ignore -q <percorso>`; se non è ignorato, proponi di aggiungerlo a `.git/info/exclude` (locale, non tocca il `.gitignore` del team). Se la scrittura in `.git/` non è permessa, mostra la riga da aggiungere a mano. Se il progetto non è un repository git, salta.
  5. Di' che vale dalla **prossima sessione** e che `/model` durante la sessione vince sempre; gli agenti di altri plugin con modello proprio (EGM, master-reviewer) lo tengono.
- [ ] **Step 2: onboarding.** Nuovo passo `### 8. Modelli per ruolo` prima di Claude Code Setup (che diventa 9, Riepilogo 10; aggiorna ogni rimando "passo 8/9" nel file). Testo: proponi la configurazione dei modelli seguendo `${CLAUDE_PLUGIN_ROOT}/commands/modelli.md`; lo sviluppatore può saltarla e farla più tardi con `/enesi-method:modelli`. Anche nella strada "configura questa macchina" (è una scelta locale): aggiungila prima del riepilogo. Nel riepilogo: modelli impostati o saltati; i file dei modelli **non** vanno committati.
- [ ] **Step 3:** `grep -n "passo [0-9]" enesi-method-plugin/skills/onboarding/SKILL.md` → rimandi coerenti con la nuova numerazione. `claude plugin validate enesi-method-plugin` → ok.
- [ ] **Step 4:** commit `feat(enesi-method): /enesi-method:modelli, modelli per ruolo in locale, proposto dall'onboarding`.

### Task 4: documentazione e versione

**Files:**
- Modify: `enesi-method-plugin/README.md` (versione, Uso, sezione Progettazione con la nuova tabella delle taglie, nuova sezione Modelli, Struttura con `agents/revisore-piano.md` e `commands/modelli.md`), `enesi-method-plugin/docs/guida.md` (§2 riscritto con i due percorsi, §1 onboarding con il passo modelli, FAQ "Posso non usare EGM"), `enesi-method-plugin/docs/installazione.md` (sezione breve sui modelli e su Fable), `enesi-method-plugin/.claude-plugin/plugin.json` (`version` 0.6.0, descrizione: piano leggero ed EGM per i progetti), `README.md` di root (tabella 0.6.0 e changelog 0.6.0).

- [ ] **Step 1:** aggiorna i testi. Tabella taglie del README:
  | Taglia | Percorso | Approvato quando |
  |---|---|---|
  | piccolo, medio | piano leggero scritto da Claude dopo poche domande, un revisore a contesto pulito (`revisore-piano`), un giro | sì dello sviluppatore dopo la revisione |
  | progetto | `/egm:egm`, `/egm:egm-draft`, `/egm:egm-review-loop` per **un** giro | correzioni del primo giro applicate; Bloccanti non corretti accettati esplicitamente |
- [ ] **Step 2:** changelog 0.6.0 (root): progettazione più leggera (perché: un review-loop EGM fino a converged costava ~100 minuti su un progetto reale, senza evitare rifacimenti), `/enesi-method:modelli`, revisore della consegna eredita il modello della sessione.
- [ ] **Step 3:** `grep -rn -E "egm-lite|egm_lite|converged|0\.5\.3" enesi-method-plugin README.md --include=*.md --include=*.json | grep -v docs/superpowers` → nessun riferimento attuale (solo changelog storici). `claude plugin validate enesi-method-plugin` → ok; `pwsh -NoProfile -File enesi-method-plugin/tests/run.ps1` → tutti PASS.
- [ ] **Step 4:** commit `docs(enesi-method): 0.6.0, progettazione leggera e modelli per ruolo`.

### Task 5: e2e (orchestratore, non subagente)
- [ ] Copia di un progetto in scratchpad (mai `~/Web` reale): `/enesi-method:progetta` piccolo e medio, contare le richieste di permesso (attese: solo salvataggio piano e svuotamento); ripresa in sessione nuova con `piano_bozza.md`.
- [ ] `/enesi-method:modelli` sulla copia con un `settings.local.json` che ha permessi: chiavi conservate, esclusione da git; in una sessione nuova: modello principale, un subagente generico su Sonnet, Explore su Haiku, `revisore-piano` eredita.
- [ ] Esiti nel documento delle prove `docs/superpowers/specs/2026-12-15-enesi-method-probes.md`.
