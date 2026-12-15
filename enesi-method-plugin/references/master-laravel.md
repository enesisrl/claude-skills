# Allegato Master Laravel

Si usa insieme a `laravel.md` e `checklist.md`. Le convenzioni del Master Laravel Enesi (UUID come chiave primaria, namespace dei moduli, classi base, campi di audit, pattern multilingua, struttura di moduli e pacchetti) le controlla l'agente `master-laravel-enesi-plugin:master-reviewer`, lanciato dal command in parallelo con te quando il plugin Master è presente. **Non duplicare quei controlli**: se vedi una violazione evidente, citala come Minore con rimando a `master-reviewer`.

## Cosa resta a te

- Il codice del progetto sta in `private/`: ogni modifica a `vendor/` è un problema Importante (le correzioni vanno in `private/packages/enesisrl/`).
- Hosting condiviso: nessun file con segreti nella radice web; `.env` e `storage/` fuori dalla radice pubblicata.
- Modelli dei moduli: rispettare `$fillable` e i campi dei form già definiti in `config.php`; il campo `draft` non compare nei form.
- Nuove voci di traduzione admin passano da `ln_upd.php`, non da modifiche manuali al database o ai file generati.
- Le migrazioni di un modulo seguono la stessa struttura delle altre del progetto (UUID, audit, soft delete, chiavi esterne con nome esplicito).
- Sicurezza, validazione, autorizzazioni, query e test: valgono `laravel.md` e `checklist.md` senza eccezioni.
