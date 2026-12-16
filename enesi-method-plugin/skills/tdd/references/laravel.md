# TDD in Laravel

Allegato della skill `tdd`. Il comando per l'intera suite e la sua cartella sono nel profilo (`verify.test`); qui sotto solo ciò che è specifico di Laravel.

## Prima di scrivere test

- **Framework**: PHPUnit di default, Pest solo se il progetto lo usa già. Mai mescolarli. Guarda `composer.json` e i file in `tests/`.
- **Laravel Boost**: solo se è installato (`laravel/boost` in `composer.json`), usa le sue linee guida e la skill `pest-testing` per la sintassi Pest. Se non c'è, non citarlo.
- **Database di test**: quello configurato dal progetto (`phpunit.xml`, `.env.testing`). Non passare a SQLite in memoria se il progetto non lo fa già.
- **Imita** i test vicini: cartelle, nomi, helper, `TestCase` di base.

## Unit o feature

- **Unit**: logica pura, senza avvio del framework né database.
- **Feature**: tutto ciò che passa da rotte, middleware, validazione, policy o database; la maggior parte dei test Laravel.
- I test HTTP verificano trasporto e validazione (stato, redirect, errori, forma JSON); le regole di business si testano nella classe che le possiede.

## Dati: factory e stati

- Fixture con le factory dei modelli, non array scritti a mano né insert manuali.
- Le varianti sono stati (`->admin()`, `->unverified()`), non attributi ripetuti in ogni test.
- `make()` se non serve salvare, `create()` se serve, `has()` / `for()` per le relazioni, `sequence()` per le varianti.
- Reimposta lo stato con il trait già usato dal progetto (`RefreshDatabase`, `DatabaseTransactions`, ...).

```php
$owner   = User::factory()->create();
$product = Product::factory()->for($owner)->outOfStock()->create();
```

## Fake dei confini

Falsifica il confine e verifica cosa è stato inviato; non fare mock delle tue classi se non serve.

| Effetto | Fake | Verifica |
|---------|------|----------|
| HTTP in uscita | `Http::fake([...])` | `Http::assertSent(...)` |
| Posta | `Mail::fake()` | `Mail::assertSent(...)` / `assertQueued` |
| Code | `Queue::fake()` | `Queue::assertPushed(...)` |
| Notifiche | `Notification::fake()` | `Notification::assertSentTo(...)` |
| File | `Storage::fake('disk')` | `Storage::disk('disk')->assertExists(...)` |
| Eventi | `Event::fake([Solo::class])` | `Event::assertDispatched(...)` |

Copri anche il fallimento della chiamata esterna (stato d'errore, timeout):

```php
Http::fake(['api.example.com/*' => Http::response(['error' => 'declined'], 402)]);
```

## Autorizzazioni

Per ogni endpoint che legge o cambia dati protetti, almeno:

- ospite: redirect al login (web) o 401 (JSON)
- utente senza permesso o non proprietario: 403
- utente abilitato: successo

```php
$this->actingAs($intruder)->deleteJson("/api/products/{$product->id}")->assertForbidden();
```

Verifica anche che la richiesta negata non abbia toccato il database.

## Validazione e test HTTP/JSON

- Validazione: `assertSessionHasErrors([...])` (web) o `assertJsonValidationErrors([...])` (JSON), un caso per ogni regola che conta.
- JSON: `getJson` / `postJson`, poi stato, `assertJsonPath` e `assertJsonStructure` per la forma da cui dipendono i client.
- Non legare i test alla struttura HTML: verifica dati, stato e messaggi.

## Comandi artisan

- Singolo test: `php artisan test --filter=test_a_guest_cannot_create_products`
- Comandi dell'applicazione: `$this->artisan('nome')->expectsOutput(...)->assertExitCode(0)`
