# enesi-method fase 2d: plugin Master 1.5.0 ed eliminazione di laravel-method

## Intento
Con la 2c il metodo generico (TDD, verifica, revisione) sta in `enesi-method`. Il plugin Master deve rimandare lì invece che a `laravel-method`, che va eliminato, e va ripulito da ciò che il metodo aziendale non vuole (agent-browser) o che rompe l'installazione su Windows (`npx` senza Node). Decide il CTO.

## Decisioni del CTO
- **Una sola versione 1.5.0** del plugin Master, costruita sopra il branch `release-1.4.0` (oggi non pubblicato: `origin/main` è alla 1.3.3), con tutta la 2d. Merge su `main` e push li fa il CTO.
- `enesi-method` richiede il Master **≥ 1.5.0** sui progetti master-laravel.
- Le scelte sotto (1-6) sono state proposte e approvate dal CTO.

## Repository
- Master: `~/Apps/master-laravel-claude-plugin` (remote `enesisrl/master-laravel-claude-plugin`), si lavora su un branch `release-1.5.0` creato da `release-1.4.0`.
- Metodo: `~/Apps/claude-skills`, branch `laravel-method-plugin-draft` (plugin `enesi-method-plugin/`, marketplace `.claude-plugin/marketplace.json`).

## Modifiche al plugin Master (1.5.0)
1. **`skills/master-tdd`**: il metodo generico è la skill `enesi-method:tdd` (non più `laravel-method:laravel-method-tdd`); se manca, dirlo e proseguire con le regole del Master. Descrizione aggiornata. Contenuto specifico invariato.
2. **`skills/master-verify`**:
   - verifica generica = `/enesi-method:consegna` (controlli del profilo, revisione a contesto pulito, ticket); se il metodo non è installato, dirlo;
   - restano gli override del Master (mai `optimize:clear`/`cache:clear`, `config:clear` dopo `config:cache`, `DB_PREFIX` e SQL raw, migration dei moduli, traduzioni con `ln:upd`, mai `vendor/`);
   - lista breve dei controlli che la consegna non fa: `composer validate`, `php artisan migrate --pretend` (da `private/`);
   - sicurezza e revisione: il revisore di `enesi-method` (lanciato dalla consegna) e l'agente `master-reviewer`; niente più `laravel-method-security` né `laravel-method-reviewer`.
3. **Unificazione revisione**: la checklist sta **solo** nella skill `master-review`. L'agente `master-reviewer` la carica (`skills: master-review`), tiene metodo e vincoli (sola lettura, `file:riga`), **non ripete** i punti della checklist e usa il **formato di report della skill**. La skill dice di usare l'agente per molti file o dentro `/enesi-method:consegna`. Nessun contenuto della checklist va perso: i punti oggi solo nell'agente (es. classi base `Crud` dei moduli, FK translations con nome esplicito) confluiscono nella skill se non ci sono già.
4. **agent-browser tolto**: cartella `skills/agent-browser/`, passo 4 di `install.ps1`/`install.sh` (CLI e binari), righe nel riepilogo finale degli installer, README e CHANGELOG. Resta nell'elenco delle copie legacy da ripulire in `~/.claude/skills/` degli installer (così chi lo aveva lo perde). Per le prove nel browser il Master rimanda a Claude in Chrome o Playwright, finestra sempre visibile (`trappole.md` e dove serve).
5. **`npx` negli installer** (`install.ps1` e `install.sh`):
   - tolte `systematic-debugging` e `verification-before-completion` (arrivano con il plugin superpowers, consigliato da `enesi-method`);
   - `tailwind-design-system`: solo se `npx` è disponibile; altrimenti messaggio "Node non trovato: skill saltata, installa Node e rilancia" e si prosegue. Su Windows nessun errore fatale (`$ErrorActionPreference = 'Stop'` non deve fermare lo script per un comando mancante);
   - intestazione "Richiede Node.js/npm" corretta (Node facoltativo).
6. **`CLAUDE.md` e `README.md` del Master**: la sezione "Metodo di lavoro: plugin `laravel-method`" diventa "Metodo di lavoro: plugin `enesi-method`" (command `/enesi-method:progetta`, `/enesi-method:consegna`, skill `enesi-method:tdd`, revisore), con l'installazione dal marketplace `enesi-claude-skills`; fallback se manca come oggi (dirlo, non bloccare).
7. **Versione**: `.claude-plugin/plugin.json`, `package.json` e marketplace del Master (se riporta la versione) a `1.5.0`; voce `1.5.0` nel CHANGELOG che riassume 1.4.0 non pubblicata + 2d.

## Modifiche a claude-skills / enesi-method
8. **Eliminazione di `laravel-method`**: cartella `laravel-method-plugin/` e voce nel marketplace `enesi-claude-skills`; README del repository (tabella e changelog). Il suo `THIRD_PARTY_NOTICES` non serve più: le parti derivate vivono in `enesi-method` con le loro note.
9. **Avviso per chi lo ha ancora**: `requirements.json` di `enesi-method` ottiene una lista `obsolete` (voce `laravel-method@enesi-claude-skills`, motivo, comando `claude plugin uninstall laravel-method@enesi-claude-skills`). `-Mode Check` e l'avviso all'avvio (`-Mode Hook`) mostrano un **avviso** (non un problema: il gate non blocca) se una copia è installata, in qualunque scope, con il comando per disinstallarla (con `cd "<percorso>"` per gli scope locali, come per EGM). Test su Mac e VM.
10. **Requisito Master**: `conditional` in `requirements.json` con `min` `1.5.0`; README e test che citano 1.4.0 aggiornati.
11. `enesi-method` versione `0.5.0`; README "Requisiti" e changelog.

## Goals / non-goals / anti-goals
- Goals: nessun rimando a `laravel-method` nel Master; Master 1.5.0 pronto da pubblicare; installer Windows che non si ferma senza Node; agent-browser assente; una sola checklist di revisione Master; `laravel-method` eliminato con avviso a chi lo ha.
- Non-goals: push e merge (li fa il CTO); riscrivere le altre skill del Master; cambiare il contenuto della checklist oltre all'unione; disinstallare plugin sulle macchine.
- Anti-goals: bloccare uno sviluppatore perché ha ancora `laravel-method`; perdere punti della checklist nell'unione; lasciare l'installer fermo su un comando mancante.

## Approcci considerati
Una sola strada sensata: modifiche puntuali ai due repository e avviso nel nostro script. Scartato: tenere `laravel-method` deprecato ma installabile (lascerebbe in giro la dipendenza da togliere).

## Decisioni mie (dal controllo del realizzatore)
- Le copie di `systematic-debugging` e `verification-before-completion` già installate da vecchi installer in `~/.claude/skills/` **restano**: niente pulizia (uno sviluppatore potrebbe averle modificate; un doppione è meno grave di una cancellazione). Gli installer smettono solo di installarle.
- Nel Master solo `plugin.json` e `package.json` portano la versione (il marketplace del Master non ha il campo).
- Il rilevamento `obsolete` riusa lo schema di `Test-PluginRule`/`Get-PluginEntries`, compresa la forma `cd "<percorso>"` per gli scope locali.

## Lasciato al realizzatore
Testo esatto delle skill e degli installer, formato dell'avviso `obsolete`, casi di test, come rilevare `npx` su Windows (`Get-Command npx -ErrorAction SilentlyContinue`).
