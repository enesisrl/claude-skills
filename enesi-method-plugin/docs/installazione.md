# Installazione di enesi-method (Mac e Windows)

Questa guida porta una macchina da zero a "requisiti a posto" per lavorare con il metodo Enesi. Si fa **una volta per macchina**; per l'uso quotidiano vedi [guida.md](guida.md).

Regola generale: il metodo **non installa mai nulla da solo**. `/enesi-method:check` ti mostra i comandi giusti per il tuo sistema e li lanci tu, nel tuo terminale.

## 1. Cosa serve prima

| | Windows | Mac |
|---|---|---|
| Claude Code | installer ufficiale ([documentazione](https://docs.claude.com/en/docs/claude-code/setup)) | installer ufficiale |
| Git | **Git for Windows** (obbligatorio: senza `git` nessun plugin si installa da GitHub) | già presente (o `xcode-select --install`) |
| PowerShell | già presente (5.1); va bene anche PowerShell 7 | `brew install powershell` (comando `pwsh`) |
| uv (per Graphify e MarkItDown) | `winget install astral-sh.uv` | `brew install uv` |
| Node.js | facoltativo: serve solo ad alcuni plugin consigliati (il plugin Master non lo usa) | facoltativo |

### Windows, passo passo

Apri **PowerShell** (non serve come amministratore):

```powershell
winget install --id Git.Git -e
winget install astral-sh.uv
```

Chiudi e riapri il terminale, poi controlla:

```powershell
git --version
uv --version
claude --version
```

Se `claude` non viene trovato, l'installer nativo non ha aggiunto `%USERPROFILE%\.local\bin` al PATH: aggiungilo da *Impostazioni › Sistema › Informazioni › Impostazioni di sistema avanzate › Variabili d'ambiente* (variabile `Path` dell'utente), poi riapri il terminale.

Su Windows i command del metodo usano lo strumento **PowerShell** di Claude Code: non serve configurare altro. Git Bash arriva con Git for Windows e serve ad alcuni plugin (per esempio superpowers).

### Mac, passo passo

Con [Homebrew](https://brew.sh):

```bash
brew install powershell uv
pwsh --version
uv --version
claude --version
```

## 2. Installa il plugin

In un terminale (stessi comandi su Mac e Windows):

```
claude plugin marketplace add https://github.com/enesisrl/claude-skills
claude plugin install enesi-method@enesi-claude-skills
```

## 3. Controlla i requisiti

Apri Claude Code in una cartella qualsiasi e lancia:

```
/enesi-method:check
```

Ti dice cosa manca, con i comandi per il tuo sistema. I requisiti obbligatori sono:

- **EGM** (Elephant Goldfish Model) ≥ 0.2.0:
  ```
  claude plugin marketplace add google/elephant-goldfish-model
  claude plugin install egm@egm
  ```
- **claude-code-setup** ≥ 1.0.0 (analizza un progetto e propone automazioni per Claude Code; l'onboarding lo lancia come ultimo passo, vedi [guida.md](guida.md#1-onboarding-del-progetto-una-volta)):
  ```
  claude plugin install claude-code-setup@claude-plugins-official
  ```
- **Graphify** (CLI e skill):
  ```
  uv tool install graphifyy --python 3.12
  graphify install
  ```

Lanciali nel tuo terminale, **riavvia Claude Code** e rilancia `/enesi-method:check` finché non risponde `enesi-method requirements: OK`.

Finché i requisiti non sono a posto, i command e le skill `enesi-method:*` sono bloccati (tranne `/enesi-method:check`). Il resto di Claude Code funziona normalmente.

### Plugin Master (solo per i progetti Master Laravel)

Sui progetti Master Laravel serve anche il plugin Master ≥ 1.5.1. Il repository è **privato**: serve un account GitHub con accesso all'organizzazione `enesisrl` e git autenticato (per esempio con `gh auth login`). Clonalo una volta, in una cartella **che tieni** (l'installer registra il plugin da lì, e da lì lo aggiorni):

```
git clone https://github.com/enesisrl/master-laravel-claude-plugin
cd master-laravel-claude-plugin
```

Poi:

- Windows: `powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1`
- Mac: `./install.sh`

L'installer registra il marketplace e installa il plugin. Dalla 1.5.1 non installa più il plugin Figma né la skill `tailwind-design-system` e non richiede Node (la 1.5.0 installava anche Figma e, senza Node, saltava solo `tailwind-design-system`). Dalla 1.5.1 il plugin Master salva i piani di `master-upgrade` nella cartella dei piani del profilo (`plans_dir`) e richiede `enesi-method` ≥ 0.5.1.

**Attenzione**: all'inizio l'installer cancella, senza chiedere, le vecchie copie manuali delle skill `master-*` e `agent-browser` in `~/.claude/skills/` e dei command `master-new-module` e `master-install` in `~/.claude/commands/` (erano le installazioni precedenti al marketplace). Se ne hai modificata una a mano, salvala prima.

## 4. Plugin consigliati (facoltativi)

In fondo a `/enesi-method:check` trovi i consigliati, con i comandi per il tuo sistema. Non bloccano mai nulla.

| Nome | A cosa serve | Note |
|---|---|---|
| **RTK** | comprime l'output dei comandi (meno token) | Windows `winget install rtk-ai.rtk`, Mac `brew install rtk`, poi `rtk init -g` |
| **MarkItDown** | converte PDF e documenti Office in Markdown prima che Claude li legga (meno token) | vedi sotto |
| **superpowers** | skill di processo: brainstorming, piani, TDD, debugging | su Windows usa Git Bash (arriva con Git for Windows) |
| **Ponytail** | diff minimi e risposte brevi | serve Node |
| **Caveman** | risposte asciutte su richiesta | serve Node; su Windows senza Git Bash il suo hook di chiusura dà un errore innocuo |

### MarkItDown

```
uv tool install markitdown-mcp --python 3.12
uv tool install "markitdown[all]" --python 3.12
claude mcp add --scope user markitdown -- markitdown-mcp
```

Il primo comando installa il server MCP, il secondo la CLI `markitdown`, il terzo registra il server in Claude Code per tutti i progetti. In una sessione chiedi a Claude di leggere un PDF "con MarkItDown": userà lo strumento `convert_to_markdown`.

**Sicurezza**: usalo solo così (STDIO). Non avviare mai `markitdown-mcp --http` o `--sse`: non ha autenticazione e legge qualsiasi file a cui hai accesso.

### Modelli per ruolo (facoltativo)

Dopo l'onboarding puoi scegliere i modelli di Claude per ruolo con `/enesi-method:modelli` (sessione principale, advisor, sviluppatori, esploratori). Le scelte restano solo sul tuo computer, per quel progetto, e valgono dalla prossima sessione. Per l'advisor la proposta è **Fable**, che richiede l'accesso e, su alcuni piani, un consenso una tantum: digita `/model fable` e conferma. Se non hai accesso a Fable, scegli "nessuno" per l'advisor: non è un errore.

## 5. Aggiornare

```
claude plugin marketplace update enesi-claude-skills
claude plugin update enesi-method@enesi-claude-skills
```

- Plugin Master: `git pull` nella sua cartella, poi di nuovo `install.ps1` / `install.sh`.
- Graphify: `uv tool upgrade graphifyy` (quando `/enesi-method:check` avvisa che la skill è indietro).
- Dopo ogni aggiornamento riavvia Claude Code.

Se avevi il vecchio plugin **`laravel-method`**, è stato sostituito da `enesi-method`. `/enesi-method:check` ti avvisa (senza bloccarti) e ti dà il comando per toglierlo:

```
claude plugin uninstall laravel-method@enesi-claude-skills
```

## 6. Problemi frequenti

**"version X is below Y … remove it with: cd "<cartella>"; claude plugin uninstall …"**
Hai una copia vecchia di un plugin installata solo per un progetto. Lancia esattamente il comando mostrato (entra nella cartella e disinstalla con lo scope indicato): conta ogni copia, non solo quella attiva.

**Windows: "l'esecuzione di script è disabilitata nel sistema in uso"**
Succede solo se lanci a mano uno script `.ps1`. Usa `powershell -NoProfile -ExecutionPolicy Bypass -File <script>`. Dentro Claude Code non serve: lo strumento PowerShell lo gestisce da sé.

**Claude chiede il permesso per un comando del metodo**
È normale per le scritture (profilo, `CLAUDE.md`, piano, tracker): il metodo le propone e le esegue solo dopo il tuo sì. Le letture e i controlli del metodo (stato iniziale di `progetta`, verifica e pulizia della consegna) sono pre-approvati: se chiedono il permesso, Claude ha aggiunto qualcosa al comando; rispondi di no e chiedigli di rilanciarlo esattamente come indicato.

**`/enesi-method:check` avvisa "graphify skill is out of date"**
Solo un avviso: `uv tool upgrade graphifyy`, poi `graphify install`.

**Credenziali di Nextcloud Deck**
Le salvi tu, nel tuo terminale, dalla cartella del progetto; il comando esatto te lo dà l'onboarding. Lo script chiede utente e **password per le app** (Nextcloud › Impostazioni personali › Sicurezza; mai la password di accesso) e non le mostra. Claude non le legge mai. Se incolli una password nella chat, considerala esposta: revocala e creane una nuova.

**Su Windows `git` non viene trovato da Claude Code**
Riavvia Claude Code dopo aver installato Git for Windows: il PATH viene letto all'avvio.
