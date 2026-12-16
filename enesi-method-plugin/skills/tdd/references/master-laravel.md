# TDD nei progetti Master Laravel

Allegato della skill `tdd`, da leggere insieme a `laravel.md`. Le specifiche dei test del Master stanno nella skill `master-laravel-enesi-plugin:master-tdd`: caricala e seguila, senza ripeterla qui. Copre:

- il database di test dedicato (`RefreshDatabase` fa `migrate:fresh`);
- `php artisan config:clear` prima dei test (mai `optimize:clear` né `cache:clear`);
- l'esecuzione di un file alla volta;
- il campo `draft` dei moduli;
- le azioni admin che scrivono.

Se il plugin Master non è installato, dillo allo sviluppatore e prosegui con `laravel.md`, controllando almeno che il database di test non sia quello di sviluppo.
