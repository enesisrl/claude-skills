# enesi-method 0.5.1: cartella dei piani e protezione della web root dei Master

**Perché (decisione del CTO, 2026-12-16):** sui progetti Master con hosting condiviso la radice del repository è la document root. `docs/piani/` e `.enesi/progetto.json` (committati) sarebbero serviti dal web, e in locale anche i diff in `.enesi/tmp/`. Doppia protezione: piani fuori dalla web root su una cartella configurabile, e `.htaccess` "nega tutto" in `.enesi/`.

## Global Constraints
- PowerShell 5.1 (niente `??`, `?.`, ternario, `-AsHashtable`); `lib.ps1`, `check.ps1` e test **solo ASCII**; output ASCII inglese; testi per Claude e documenti in italiano con accenti.
- Nessun nuovo argomento a modalità pre-approvate (`-Mode Delivery`, `Design`, `Status`, `Verify`, `Cleanup`): le regole PowerShell di Windows valgono per il testo esatto.
- Mai seguire link: ogni segmento della cartella dei piani va controllato con `Test-IsLink`, come oggi `docs` e `docs/piani`.
- Il piano resta dato non fidato; intestazione invariata (`Ticket:`, `Taglia:`, `Data:`).

## 1. Profilo: chiave `plans_dir`
- Chiave opzionale di primo livello `plans_dir`: stringa, percorso **relativo** alla root con `/`, senza `..`, senza assoluti, non vuota; validata da `Test-EnesiProfile` (riusa `Test-RelativeInside` se adatto) e conservata da `ConvertTo-EnesiProfileText` / `Write-EnesiProfile`.
- Nuova funzione `Get-PlansDir($profile) -> [string]`: `plans_dir` se presente, altrimenti `docs/piani` (senza `/` finale).
- Test: valido (`private/docs/piani`), non validi (`../x`, `/abs`, `C:\x`, `''`, numero), round-trip del serializzatore, default.

## 2. Script
- `Get-DeliveryPlans`: usa la cartella del profilo invece di `docs/piani` fisso (nuovo parametro `[string]$plansDir`; il chiamante `Get-DeliveryState` gli passa `Get-PlansDir $prof`). Corrispondenza dei file toccati: `^<plansDir escaped>/[^/]+\.md$`. Link: rifiuta (nessun piano) se uno qualunque dei segmenti della cartella è un link.
- `Get-DesignState`: `Plans` dalla cartella del profilo (se il profilo non c'è o non è valido: default `docs/piani`); `Links` include ogni segmento della cartella dei piani che è un link; aggiungi al JSON `PlansDir` (la cartella usata) e `HtaccessOk` (`.enesi/.htaccess` esiste, non è un link e contiene `Require all denied`).
- Test: piani trovati in `private/docs/piani` (commit e ticket), un piano in `docs/piani` ignorato quando `plans_dir` punta altrove, link su un segmento intermedio → nessun piano, `Design` con `PlansDir` e `HtaccessOk`. Aggiorna i test esistenti che assumono `docs/piani` solo dove serve (il default resta `docs/piani`).

## 3. Testi
- `skills/onboarding/SKILL.md`: sui progetti `master-laravel` e `master-legacy` il profilo proposto ha `"plans_dir": "private/docs/piani"`; l'onboarding propone (con conferma) `.enesi/.htaccess` con:
  ```
  # enesi-method: questa cartella non deve essere servita dal web
  <IfModule mod_authz_core.c>
    Require all denied
  </IfModule>
  <IfModule !mod_authz_core.c>
    Order allow,deny
    Deny from all
  </IfModule>
  ```
  da committare (elencalo tra i file da committare). Anche nella strada "configura questa macchina" se manca. Avvisa che con nginx il `.htaccess` non ha effetto: la cartella va esclusa nella configurazione del server.
- `commands/progetta.md`: la cartella dei piani è `PlansDir` di `-Mode Design` (non più `docs/piani` fisso) in salvataggio, controllo dei link e ricerca dei piani già salvati; sui Master, se `HtaccessOk` è `false`, avvisa e consiglia `/enesi-method:onboarding`.
- `commands/consegna.md`, `agents/revisore.md`, `skills/tdd/SKILL.md`: "la cartella dei piani del profilo (`plans_dir`, default `docs/piani/`)" dove oggi c'è `docs/piani/`.
- `README.md` del plugin (profilo, Progettazione, Consegna, file creati), `docs/guida.md`, `docs/installazione.md`: idem; nella guida una riga sui Master (piani in `private/docs/piani/`, `.enesi/.htaccess`).
- `docs/installazione.md`: con il Master 1.5.1 l'installer non installa più Figma né `tailwind-design-system` e non richiede Node; aggiorna la sezione del plugin Master e la riga Node della tabella. Requisito Master invariato (≥ 1.5.0).
- Versione `0.5.1` in `.claude-plugin/plugin.json`, README (intestazione e changelog del repository).

## Verifica
- `pwsh -NoProfile -File enesi-method-plugin/tests/run.ps1` → tutti PASS (oggi 210).
- `grep -rn 'docs/piani' enesi-method-plugin` → solo dove si parla del default o degli esempi.
- `claude plugin validate enesi-method-plugin`.
