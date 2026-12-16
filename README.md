# Enesi Claude Skills

Marketplace di **plugin per [Claude Code](https://claude.com/claude-code)** sviluppato da **Enesi srl**.

Questo repository raccoglie un insieme di plugin (skill e command) pensati per automatizzare attività ricorrenti del flusso di lavoro: audit SEO/GEO/AEO di siti web, audit di performance di siti Master Laravel Enesi, audit di sicurezza e metodo di lavoro per progetti Laravel. Tutti i plugin sono dichiarati in un unico marketplace e possono essere installati singolarmente.

---

## Indice

- [Cos'è un marketplace Claude Code](#cosè-un-marketplace-claude-code)
- [Installazione del marketplace](#installazione-del-marketplace)
- [Plugin disponibili](#plugin-disponibili)
  - [seo-geo-aeo](#seo-geo-aeo)
  - [perf-audit](#perf-audit)
  - [web-vuln-audit](#web-vuln-audit)
  - [security-report](#security-report)
  - [laravel-method](#laravel-method)
  - [enesi-method](#enesi-method)
- [Struttura del repository](#struttura-del-repository)
- [Changelog](#changelog)
- [Sviluppo e contributi](#sviluppo-e-contributi)

---

## Cos'è un marketplace Claude Code

Un *marketplace* è un repository che raccoglie più plugin Claude Code descritti nel file `.claude-plugin/marketplace.json`. Una volta aggiunto il marketplace, puoi installare i singoli plugin con `claude plugin install <nome>`.

Ogni plugin di questo repository è di uno di questi tipi:

- **Skill**: si attiva automaticamente in base a quello che chiedi a Claude in linguaggio naturale (nessun comando da digitare).
- **Command**: si invoca esplicitamente con uno slash command (es. `/seo-report`).

---

## Installazione del marketplace

```bash
# 1. Aggiungi il marketplace
claude plugin marketplace add https://github.com/enesisrl/claude-skills

# 2. Installa i plugin che ti servono
claude plugin install seo-geo-aeo
claude plugin install perf-audit
claude plugin install web-vuln-audit
claude plugin install security-report
claude plugin install laravel-method
claude plugin install enesi-method
```

Per aggiornare un plugin già installato:

```bash
claude plugin update <nome-plugin>
```

---

## Plugin disponibili

| Plugin | Tipo | Versione | Descrizione breve |
|--------|------|----------|-------------------|
| [`seo-geo-aeo`](#seo-geo-aeo) | Command | 3.0.0 | `/seo-report`: report SEO / GEO / AEO orchestrato su `claude-seo`, in italiano con design system Enesi (PDF) |
| [`perf-audit`](#perf-audit) | Command | 1.0.0 | Audit di performance a imbuto per siti Master Laravel Enesi, con report prioritizzato |
| [`web-vuln-audit`](#web-vuln-audit) | Command | 1.0.0 | `/vuln-audit`: audit di vulnerabilità dinamico (DAST) di un sito web live, passivo/attivo, con report OWASP |
| [`security-report`](#security-report) | Command | 1.0.0 | `/security-report`: report di sicurezza unificato che orchestra SAST/DAST/segreti/dipendenze/container, con conferma dei controlli |
| [`laravel-method`](#laravel-method) | Skill + agente | 1.0.0 | TDD, verifica pre-merge e checklist di sicurezza per progetti Laravel, più un revisore PHP/Laravel in sola lettura |
| [`enesi-method`](#enesi-method) | Hook + command + skill + agente | 0.4.0 | `/enesi-method:check`: verifica i requisiti dello sviluppatore e blocca il metodo finché non è a norma; `/enesi-method:onboarding`: onboarding del progetto (profilo di verifica, `CLAUDE.md`, Laravel Boost); `/enesi-method:progetta`: piano approvato con EGM prima del codice, in `docs/piani/`; skill `enesi-method:tdd`; `/enesi-method:consegna`: verifica, revisione col piano e commento sul ticket prima del push |

---

### seo-geo-aeo

Command `/seo-report` che produce un **report di audit di un sito** su tre dimensioni della visibilità di ricerca moderna, **in italiano con il design system Enesi** (PDF):

- **SEO** — ottimizzazione per i motori tradizionali (Google, Bing): title, meta description, struttura degli heading, schema markup, link interni, qualità dei contenuti, performance;
- **GEO** — *Generative Engine Optimization* per i motori AI (Perplexity, ChatGPT Search, Google AI Overviews, Gemini): segnali E-E-A-T, chiarezza delle entità, densità informativa, autorevolezza dell'autore;
- **AEO** — *Answer Engine Optimization* per featured snippet e ricerca vocale: FAQ schema, HowTo schema, heading formulati come domande, risposte dirette.

**Perché un command e non una skill.** Con `claude-seo` installato, le sue skill (`seo`, `seo-audit`, `seo-page`, …) si attivano sugli stessi trigger naturali (la parola "SEO", "audit", una URL): una skill auto-attivante nostra competerebbe con quelle, col rischio concreto di eseguire la skill sbagliata. Per questo il plugin espone uno **slash command esplicito** (`/seo-report`), che delega in modo altrettanto esplicito alla skill `claude-seo:seo-audit`.

**Architettura — orchestratore + report Enesi.** Il command **non riesegue** l'analisi: delega l'audit al plugin **[`claude-seo`](https://github.com/AgriciDaniel/claude-seo)** (di AgriciDaniel), ne ingerisce l'envelope completo (`audit-data.json`, findings, action plan) e lo mappa nel **report Enesi**, renderizzato in PDF. `claude-seo` fa l'analisi completa (technical SEO, content/E-E-A-T, schema, Core Web Vitals, AI-search/GEO, hreflang, local, SXO, immagini, health score /100 e action plan); il command aggiunge i tre assi SEO/GEO/AEO, il design system Enesi, la lingua italiana e il PDF da consegnare al cliente.

Il report finale è un PDF A4 (fino a 14 pagine: cover a 3 assi + health score pesato /100, pagine analizzate, analisi per dimensione, raccomandazioni prioritarie, criticità per severità — paginate, snippet schema pronti, piano d'azione a sprint, punti di forza, SXO opzionale, glossario), generato a partire da `assets/report-template.html` — la versione autonoma del template `templates/report-seo/ReportSeo.dc.html` del progetto **Enesi Design System** su claude.ai/design.

**Requisiti:**

- Plugin **`claude-seo`** installato (motore di analisi):
  ```bash
  claude plugin marketplace add https://github.com/AgriciDaniel/claude-seo
  claude plugin install claude-seo
  ```
- **WeasyPrint** per la conversione HTML→PDF (già installato da `claude-seo`; in alternativa `pip install weasyprint`).
- *(Opzionale, consigliato)* credenziali Google/API in `claude-seo` per Core Web Vitals **di campo** (via CrUX/PageSpeed — API, niente browser), backlink e GSC/GA4. Prima di ogni audit il command **verifica le credenziali e avvisa** se mancano (performance euristiche vs reali).

> **Generazione PDF senza browser.** Il command usa **WeasyPrint** (motore HTML→PDF senza browser) perché le regole globali Enesi vietano l'avvio di un browser in modalità headless. Chrome `--headless --print-to-pdf` resta solo come fallback, da autorizzare esplicitamente.

**Utilizzo:**

```
/seo-report <url> [quick|full]
```

- `<url>`: il sito da auditare (se omesso, viene chiesto).
- `quick` | `full` (facoltativo): profondità dell'audit; se omesso, il command chiede.

Esempi: `/seo-report https://www.esempio.it full` · `/seo-report esempio.it`

---

### perf-audit

Command `/perf-audit` che esegue un **audit di performance a imbuto** (misura → isola → scava) su siti **Master Laravel Enesi** (Laravel 12, UUID, tabelle di traduzione, URL SEO `rewurl_*`, codice in `private/`).

Localizza prima *dove* sta il tempo (server vs DB vs rete vs frontend) con misure black-box, poi scende nel dettaglio solo sul layer colpevole, confrontando ogni numero con soglie di riferimento. Copre 8 fasi:

1. **Setup/detect** e scelta delle URL di prova reali (rotte SEO);
2. **Baseline TTFB** (cold/warm, DNS/connect/TLS separati);
3. **Carico/concorrenza** con `hey`/`ab`/`wrk` (percentili p50…p99) — *solo se autorizzato*;
4. **Profiling server-side**: query count & N+1 (Debugbar, **Telescope**, Clockwork);
5. **Database**: top query per latenza, `EXPLAIN`, indici mancanti su FK UUID e `rewurl`;
6. **Cache & config infra**: OPcache, cache buildate, driver cache/sessione, Redis, Meilisearch;
7. **Chiamate esterne sincrone** nel render (Stripe/shipping/social);
8. **Frontend/delivery** (Lighthouse) e **risorse server**.

Adotta un **doppio passaggio** — Pass A diagnostico (`APP_DEBUG=true`, Debugbar/Telescope) per la struttura, Pass B realistico (`APP_DEBUG=false`, OPcache, cache buildate, Redis) per il numero che il cliente sente — e sa attingere anche a **Laravel Pulse** e ad APM (Sentry, New Relic, Datadog) se presenti. Gli audit ampi vengono delegati a subagenti read-only paralleli.

**Utilizzo:**

```
/perf-audit [url-prod] [url-staging-o-locale]
```

- Senza argomenti usa il locale `http://127.0.0.1:8000` e avvisa che la diagnosi è parziale.
- Con più URL, il **primo** è il bersaglio principale (di solito produzione), gli altri per confronto.

Produce un report `private/storage/perf-audit/report-<TS>.md` con finding prioritizzati nel formato `Problema | Evidenza | Impatto | Fix | Sforzo`, separando **quick-win** (≤1h) e **interventi strutturali**.

**Requisiti:** `curl`, `ab`, `wrk` nativi; `hey` e `lighthouse` via Docker; `jq`. I load test contro produzione vanno eseguiti **solo con autorizzazione esplicita** e su pagine in lettura.

---

### web-vuln-audit

Command `/vuln-audit` per un **audit di vulnerabilità dinamico (DAST)** su un **sito web in esecuzione**: sonda il sito dall'esterno (black-box) e produce un report prioritizzato con mappatura OWASP. È il complemento *runtime* di `/security-review` (che invece analizza il **codice sorgente**, white-box).

Il cardine sono le **due modalità**:

| Modalità | Quando | Cosa fa |
|----------|--------|---------|
| **Passiva** (default) | Qualsiasi dominio, anche di terzi | Solo osservazione non intrusiva: security header, TLS/SSL, cookie flag, esposizione di file sensibili (`.env`, `.git`, dump), directory listing, debug mode, CORS, check specifici per stack (Laravel, WordPress) |
| **Attiva** (`--active`) | **Solo** domini gestiti dall'utente o autorizzati | Aggiunge `nmap`, `nikto`, OWASP ZAP, `nuclei`, `sqlmap` mirato, con **doppia conferma** prima di lanciare i tool intrusivi |

**Autorizzazione (regola zero):** scansionare un sistema non proprio senza consenso può essere illegale (art. 615-ter c.p.). Il comando chiede sempre conferma, resta in passiva finché non è autorizzato, vieta la modalità attiva su target di terzi e non esegue mai test distruttivi (DoS, modifica dati, prove su checkout, brute-force). Audit ampi vengono delegati a **subagenti read-only paralleli** che restituiscono solo riassunti strutturati.

**Installazione:**

```bash
claude plugin install web-vuln-audit
```

**Utilizzo:**

```
/vuln-audit https://www.sito.it                 # passiva (sicura ovunque)
/vuln-audit https://staging.sito.it --active    # attiva (solo domini autorizzati)
```

---

### security-report

Command `/security-report`: un **orchestratore di sicurezza** che produce **un unico report prioritizzato** coordinando i migliori strumenti disponibili sulla macchina — plugin Claude Code e tool CLI — invece di rifare tutto a mano. È il livello *orchestratore* sopra gli altri plugin: `/security-review` fa review del **codice**, `/vuln-audit` fa **DAST** sul sito live; qui vengono messi in fila insieme a SAST/segreti/dipendenze/container e i risultati fusi in un report solo.

**Conferma interattiva:** all'avvio chiede sempre *quali* dimensioni eseguire (SAST codice · DAST sito live · segreti · dipendenze · container · conformità OWASP), il target (repo e/o URL) e — solo per il DAST — autorizzazione e modalità (passiva/attiva, stessi guardrail di `/vuln-audit`). Poi mostra il piano e attende il via.

**Strumento preferito → fallback**, per non ridurre mai la copertura in silenzio:

| Dimensione | Preferito | Fallback |
|------------|-----------|----------|
| **SAST** | `semgrep --config auto` | `/security-review` (review LLM) |
| **Segreti** | `gitleaks` / `trufflehog` | Secret Scanner → grep di pattern su repo e history git |
| **Dipendenze** | `osv-scanner` / `grype` | `composer audit` + `npm audit` |
| **DAST** | `/vuln-audit <url>` | `nmap`/`nikto`/`nuclei` → check passivi via `curl`/`openssl` |
| **Container** | `trivy` | `grype` → skip con nota |

Esegue le dimensioni su **subagenti paralleli read-only** (ognuno restituisce solo una tabella strutturata) e produce un report unico con dedup tra fonti, gravità normalizzata (Critica→Info), mappatura **OWASP Top 10**, tabella di copertura e separazione quick-win vs interventi strutturali. I segreti sono sempre **oscurati**. Nessuna dipendenza è obbligatoria: funziona anche solo con i fallback base.

**Installazione:**

```bash
claude plugin install security-report
```

**Utilizzo:**

```
/security-report .                              # solo repo corrente
/security-report https://www.sito.it            # solo sito live
/security-report . https://www.sito.it          # repo + sito live
```

---

### laravel-method

Metodo di lavoro **generico** per progetti Laravel: tre skill e un agente revisore in sola lettura. Non contiene convenzioni di un progetto specifico (restano nel suo `CLAUDE.md`, che ha sempre la precedenza). Nessun hook, nessuna soglia di coverage.

- **`laravel-method-tdd`** — red-green-refactor, unit vs feature, factory e state, fake (Http, Mail, Queue, Notification, Storage, Event), test di autorizzazione. PHPUnit di default, Pest solo se già configurato; con Laravel Boost rimanda alla sua skill `pest-testing`.
- **`laravel-method-verify`** — verifica pre-merge a fasi (ambiente, Composer, Pint, PHPStan/Psalm, test, `composer audit`, migrazioni con `--pretend`, readiness, scheduler e queue) con tabella di esito. Ambiente e Composer fermano tutto; non usa `optimize:clear`.
- **`laravel-method-security`** — checklist per lo scheletro Laravel 11+: mass assignment, SQL raw, XSS Blade, CSRF, upload, rate limit, sessione, segreti, dipendenze, autorizzazione.
- **`laravel-method-reviewer`** (agente, tools `Read`, `Grep`, `Glob`, modello `opus`) — riceve diff o elenco file e gli esiti dei controlli, restituisce rilievi blocker/suggerimento/nit con `file:riga`, motivo e correzione. Non esegue nulla.

Il testo è riscritto da progetti MIT (ECC, agency-agents): licenze in `laravel-method-plugin/THIRD_PARTY_NOTICES.md`.

**Esempi d'uso:**

> - "Scrivi i test per questa feature, partendo dal test che fallisce"
> - "Verifica il progetto prima del merge"
> - "Usa laravel-method-reviewer su questo diff"

---

### enesi-method

Metodo di lavoro Enesi. Fase 1: **verifica dei requisiti dello sviluppatore**. Uno script PowerShell (Windows nativo e Mac) controlla che siano presenti **EGM**, **Graphify** e **claude-code-setup**; hook di Claude Code (non il modello) bloccano skill, command e subagenti `enesi-method:*` finché la macchina non è a norma.

- **`/enesi-method:check`** — mostra cosa manca con i comandi di installazione per il tuo OS (senza eseguirli) e i plugin consigliati (Ponytail, RTK, Caveman, Superpowers), mai bloccanti.
- **`/enesi-method:onboarding`** (fase 2a) — onboarding di un progetto, esistente o nuovo: rileva il tipo di sito (Master Laravel, Laravel, Master legacy, altro), crea o integra `CLAUDE.md`, installa Laravel Boost (sui Master configurato per funzionare dalla root), scrive il profilo di verifica `.enesi/progetto.json` e lancia `claude-automation-recommender`. Chiede conferma prima di ogni installazione. Il plugin Master è requisito solo nei progetti Master Laravel. All'avvio, in un repository senza profilo, Claude riceve un avviso (non bloccante).
- **Prerequisiti**: Windows, Git for Windows (serve già per installare plugin da GitHub); Mac, `pwsh` (`brew install powershell`).
- **Limite**: se PowerShell non parte l'hook fallisce in modo non bloccante (fail-open). È autocertificazione contro le dimenticanze; la branch protection su `main` è a cura del CTO.
- **Roadmap**: `laravel-method` verrà rimosso e generalizzato dentro `enesi-method`.

- **`/enesi-method:consegna`** (fase 2b) — prima del push: verifica con i comandi del profilo, revisione del codice a contesto pulito (agente `revisore`), commento e cambio di stato sul ticket con conferma, riepilogo "puoi fare il push". Nessun attestato, nessun hook git; il push resta allo sviluppatore.
- **`/enesi-method:progetta`** (fase 2c) — progettazione prima del codice, come regia sopra EGM: ticket collegato, taglia del lavoro (piccolo, medio, progetto), il prossimo command EGM da digitare con le bozze in `.enesi/tmp/egm/`, piano approvato dai revisori a contesto pulito e salvato in `docs/piani/`. Non scrive codice e non committa; la consegna confronta poi il codice con il piano.
- **skill `enesi-method:tdd`** (fase 2c) — ciclo rosso, verde, refactor partendo dal piano approvato; la suite intera passa dallo script del plugin (`-Mode Verify -Check test`). È una scelta dello sviluppatore, proposta da `progetta` quando il profilo ha un comando di test.

Dettagli in [`enesi-method-plugin/README.md`](enesi-method-plugin/README.md).

---

## Struttura del repository

```
claude-skills/
├── .claude-plugin/
│   └── marketplace.json          ← dichiarazione del marketplace e dei plugin
├── seo-plugin/
│   ├── .claude-plugin/plugin.json
│   ├── assets/report-template.html   ← template report Enesi (design)
│   ├── commands/seo-report.md        ← command /seo-report
│   ├── README.md
│   └── .gitignore
├── perf-audit-plugin/
│   ├── .claude-plugin/plugin.json
│   ├── commands/perf-audit.md
│   └── README.md
├── web-vuln-audit-plugin/
│   ├── .claude-plugin/plugin.json
│   ├── commands/vuln-audit.md
│   └── README.md
├── security-report-plugin/
│   ├── .claude-plugin/plugin.json
│   ├── commands/security-report.md
│   └── README.md
├── enesi-method-plugin/
│   ├── .claude-plugin/plugin.json
│   ├── hooks/hooks.json              ← SessionStart + gate PreToolUse / UserPromptExpansion
│   ├── commands/check.md             ← command /enesi-method:check
│   ├── commands/consegna.md          ← command /enesi-method:consegna
│   ├── commands/progetta.md          ← command /enesi-method:progetta
│   ├── agents/revisore.md            ← revisore della consegna
│   ├── skills/onboarding/SKILL.md    ← skill /enesi-method:onboarding
│   ├── skills/tdd/                   ← skill enesi-method:tdd (SKILL.md + references/)
│   ├── scripts/check.ps1, lib.ps1
│   ├── requirements.json
│   ├── tests/
│   └── README.md
├── laravel-method-plugin/
│   ├── .claude-plugin/plugin.json
│   ├── skills/
│   │   ├── laravel-method-tdd/SKILL.md
│   │   ├── laravel-method-verify/SKILL.md
│   │   └── laravel-method-security/SKILL.md
│   ├── agents/laravel-method-reviewer.md
│   ├── THIRD_PARTY_NOTICES.md
│   └── README.md
└── README.md                     ← questo file
```

Ogni plugin ha:

- un `plugin.json` con nome, versione, descrizione e autore;
- una `SKILL.md` (per le skill) o un file in `commands/` (per i command) che contiene le istruzioni operative — la *source of truth* del comportamento;
- un `README.md` dedicato con installazione e dettagli specifici.

---

## Changelog

Aggiornamenti notevoli dei plugin. La versione corrente di ogni plugin è nella colonna *Versione* della tabella [Plugin disponibili](#plugin-disponibili).

### seo-geo-aeo

- **3.0.0** — Da skill auto-attivante a **slash command esplicito `/seo-report`**, per evitare conflitti di routing con le skill di `claude-seo`. Ingestione dell'envelope completo di `claude-seo` (severità complete, SXO, business intelligence), campionamento della lingua del cliente, verifica HTTP degli header reali, **controllo credenziali Google/backlink con avviso** all'utente. Template Enesi con pagina SXO opzionale, paginazione robusta (pagine ad altezza fissa, numero pagina nell'header, footer con indirizzo legale solo in cover) e criticità paginate.
- **2.0.0** — Riscrittura come **orchestratore su `claude-seo`** con report PDF in italiano e design system Enesi (3 assi SEO/GEO/AEO + health score pesato /100). Output solo PDF via WeasyPrint (senza browser headless); rimossa la skill standalone e l'integrazione PageSpeed locale.
- **1.x** — Skill standalone precedente (scoring deterministico interno, output Word/PDF generico).

### perf-audit

- **1.0.0** — Release iniziale: command `/perf-audit` per l'audit di performance a imbuto (misura → isola → scava) su siti Master Laravel Enesi (TTFB, carico/concorrenza, profiling N+1, database, cache, chiamate esterne, frontend), con report finale prioritizzato.

### web-vuln-audit

- **1.0.0** — Release iniziale: command `/vuln-audit` per l'audit di vulnerabilità dinamico (DAST) a imbuto (ricognizione → superficie → profondità) su un sito web live. Due modalità (passiva su qualsiasi dominio, attiva solo su domini autorizzati con `nmap`/`nikto`/ZAP/`nuclei`/`sqlmap`), regola zero di autorizzazione con doppia conferma, fan-out su subagenti read-only e report finale prioritizzato con mappatura OWASP Top 10 e separazione quick-win vs interventi strutturali.

### security-report

- **1.0.0** — Release iniziale: command `/security-report`, orchestratore che produce un report di sicurezza unificato coordinando i migliori strumenti disponibili (SAST con `semgrep`, DAST con `/vuln-audit`, segreti con `gitleaks`, dipendenze con `osv-scanner`/`composer audit`/`npm audit`, container con `trivy`), con fallback su `/security-review`. Conferma interattiva dei controlli da eseguire, detect delle capacità con fallback dichiarati, esecuzione su subagenti paralleli read-only, dedup tra fonti e report unico con gravità normalizzata, mappatura OWASP Top 10 e tabella di copertura.

---

### laravel-method

- **1.0.0** — Release iniziale: skill `laravel-method-tdd`, `laravel-method-verify`, `laravel-method-security` e agente `laravel-method-reviewer` (solo Read, Grep, Glob; modello opus). Generico per Laravel, senza hook né soglie di coverage; testo riscritto da fonti MIT con `THIRD_PARTY_NOTICES.md`.

### enesi-method

- **0.4.0** — Progettazione e TDD: command `/enesi-method:progetta` (regia sopra i workflow EGM: ticket spostato in `states.start` con conferma, taglia piccolo/medio/progetto, piano approvato salvato in `docs/piani/`), skill `enesi-method:tdd` con allegati Laravel e Master, piani passati al revisore della consegna con avviso `no plan found`, `-Mode Deck -ToStack` anche verso `states.start`, riga `EGM artifact directory` proposta dall'onboarding.
- **0.3.0** — Consegna: command `/enesi-method:consegna` (controlli iniziali, verifica per controllo, revisione con l'agente `revisore` e allegati per stack, forzatura confermata, commento e stato sul ticket con conferma, riepilogo), modalità `Delivery` e `Verify` dello script, `timeout` per controllo nel profilo.
- **0.2.0** — Onboarding del progetto: skill `/enesi-method:onboarding` (8 passi: sito nuovo o esistente, rilevamento, plugin Master, `CLAUDE.md`, Laravel Boost in root sui Master, profilo, Claude Code Setup, riepilogo), modalità `Detect` e `Profile` dello script, profilo `.enesi/progetto.json` con impronta approvata fuori dal repository, file locale `locale.json` per i percorsi degli eseguibili, avviso di onboarding all'avvio, plugin Master requisito nei soli progetti Master Laravel.
- **0.1.0** — Release iniziale: verifica dei requisiti (EGM, Graphify, claude-code-setup), hook `SessionStart` (avviso) e gate `PreToolUse` / `UserPromptExpansion` su `enesi-method:*`, command `/enesi-method:check` con plugin consigliati.

---

## Sviluppo e contributi

- **Aggiungere un plugin**: crea una nuova cartella `<nome>-plugin/` con il suo `.claude-plugin/plugin.json` e la skill/command, poi aggiungi la voce corrispondente in `.claude-plugin/marketplace.json`.
- **Versionamento**: aggiorna il campo `version` nel `plugin.json` del plugin modificato.
- **Autore / contatti**: Emanuele Toffolon — `emanuele.toffolon@enesi.it`.

---

*Plugin Claude Code — Enesi srl.*
