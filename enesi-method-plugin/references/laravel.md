# Allegato Laravel

Si aggiunge alla checklist generica. Il `CLAUDE.md` del progetto prevale. Nello scheletro attuale (Laravel 11+) middleware, gestione eccezioni e rotte si configurano in `bootstrap/app.php`, non in `app/Http/Kernel.php`; le policy sono scoperte in automatico.

## Critico

- **SQL da input**: `DB::raw`, `whereRaw`, `selectRaw`, `orderByRaw`, `havingRaw`, `DB::statement`, `DB::select` con valori dell'utente. I frammenti grezzi usano binding (`whereRaw('price > ?', [$min])`); nomi di colonna e direzioni si confrontano con una lista ammessa.
- **Mass assignment**: `$guarded = []`, `create($request->all())`, `update($request->all())`. Servono `$fillable` espliciti e scritture da `$request->validated()` o `$request->safe()->only([...])`. Mai `role`, `is_admin`, `user_id`, proprietario o tenant dal client.
- **Autorizzazione mancante**: record caricato per id senza policy, gate, `authorize()`, middleware `can` o query limitata all'utente (IDOR). Le rotte amministrative stanno dietro middleware.
- **XSS**: `{!! !!}` su dati non sotto il tuo controllo; valori in `<script>`, gestori di eventi, `href`/`src` (URL `javascript:`), uso di `@json`.
- **CSRF**: i form hanno `@csrf` e `@method`; segnala voci nell'elenco delle esclusioni (`validateCsrfTokens(except: [...])` in `bootstrap/app.php`) che non siano webhook verificati con firma.
- **Upload**: validazione `file`, `mimes`/`mimetypes` o `image`, `max`; nome generato (`store()`, `hashName()`), mai quello del client; file privati serviti da rotta autorizzata o URL firmato, non dentro la cartella pubblica eseguibile.
- **Segreti e configurazione**: `env()` solo dentro `config/*.php` (il codice usa `config()`); `.env` non versionato; in produzione `APP_DEBUG=false`, `APP_KEY` impostata. Dietro un bilanciatore i proxy fidati si impostano con `$middleware->trustProxies(at: [...])`; `'*'` va bene solo se l'app è raggiungibile solo dal proxy.
- **Funzioni pericolose**: `eval`, `unserialize` su dati non fidati, `shell_exec`/`exec`/`system`/`passthru` con input, `extract` su dati della richiesta, `redirect($request->input('url'))` senza lista ammessa.
- **Password**: `Hash::make`, mai MD5/SHA1.
- **Eccezioni ingoiate** (`catch (\Exception $e) {}`) su percorsi critici.

## Importante

- Azioni senza validazione (FormRequest o `$request->validate`); `$request->all()` o `$request->input()` usati come input fidato; regole senza `exists`/`unique` dove servono.
- **N+1**: relazioni lette in cicli o nella serializzazione senza `with()`/`load()`.
- Modelli senza `$fillable`/`$casts` dove il progetto li usa; cast sbagliati su soldi, date, booleani.
- Più scritture senza `DB::transaction`; job in coda non idempotenti.
- Logica di business in controller o Blade quando il progetto la tiene altrove (servizi, azioni, modelli).
- Comportamento nuovo senza test, in particolare autorizzazioni e validazioni (feature test).
- Limiti di richieste assenti su login, reset password, OTP, registrazione (`RateLimiter::for` e middleware `throttle:`).
- Sessione: rigenerazione dell'id al login e al cambio di privilegi, invalidazione al logout.
- **Migrazioni**: leggi ogni migrazione nel diff; segnala drop, rename, cambi di tipo, `NOT NULL` su tabelle piene; `down()` presente e corretto; nessun dato perso senza piano di backup.
- **Pronto al rilascio**: `config:cache` e `route:cache` falliscono con closure nelle rotte o `env()` fuori dalla configurazione; nuove variabili d'ambiente da aggiungere a `.env.example`; `composer.lock` aggiornato con le dipendenze nuove.
- Scheduler e code: nuovi comandi pianificati o job con timeout, tentativi e gestione dei fallimenti (`failed()`, `tries`, `backoff`).

## Minore

- `dd()`, `dump()`, `var_dump()` rimasti; import inutilizzati; tipi mancanti dove il codice vicino li usa.
- Intestazioni di risposta: non aggiungere `X-XSS-Protection: 1; mode=block` (obsoleta); utili `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `frame-ancestors`, HSTS su HTTPS, solo se il progetto già imposta intestazioni.
- Non pretendere `strict_types`, `final`, `readonly` o altre regole di stile che il progetto non segue.

## Non leggibile da qui

Pint, PHPStan/Psalm, `php artisan test` e `composer audit` non li puoi eseguire: contano gli esiti passati dal command.
