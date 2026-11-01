---
name: laravel-method-tdd
description: >
  Test-driven development in a Laravel project: red-green-refactor, unit vs feature tests,
  factories and states, fakes for Http, Mail, Queue, Notification, Storage and Event,
  authorization tests. Use when writing or fixing Laravel tests with PHPUnit or Pest, or building
  a feature test-first. Italiano: "scrivi i test", "TDD in Laravel", "test di una feature".
metadata:
  origin: "Rewritten from ECC skills/laravel-tdd (MIT, affaan-m/ECC); see THIRD_PARTY_NOTICES.md"
---

# Laravel TDD

Generic method for Laravel projects. Project conventions (naming, base classes, test database) live in the project's own `CLAUDE.md`: read it first and follow it over anything here.

## Before writing tests

- **Framework**: PHPUnit by default; Pest only if the project already uses it. Never mix the two in one project. Check `composer.json` and the existing files in `tests/`.
- **Laravel Boost**: if the project has it installed (`laravel/boost` in `composer.json`), use its guidelines and its `pest-testing` skill for Pest syntax instead of duplicating them here.
- **Test database**: use the one the project configures (`phpunit.xml`, `.env.testing`). Do not switch it to SQLite in memory unless the project already does.
- **Imitate** the neighbouring tests: folder layout, naming, helpers, base `TestCase`.

## The cycle

1. **Red** — write one test for one behaviour and run it. It must fail for the right reason (missing behaviour, not a typo or a missing table).
2. **Green** — write the least code that passes. Run the test again.
3. **Refactor** — clean up with the test green. Run the related tests after each change.

Run the single test while working, the whole suite before finishing:

```bash
php artisan test --filter=test_a_guest_cannot_create_products
php artisan test
```

## Unit or feature

- **Unit**: pure logic with no framework boot or database (value calculations, formatters, small services).
- **Feature**: anything that goes through routes, middleware, validation, policies or the database. Most Laravel tests are feature tests.
- Keep HTTP tests about transport and validation (status, redirect, errors, JSON shape). Put business rules in tests of the class that owns them.
- Test through the public interface, not private methods. Do not test Laravel itself.

## Data: factories and states

- Build fixtures with model factories, not hand-written arrays or manual inserts.
- Express variations as states (`->admin()`, `->unverified()`, `->outOfStock()`), not as one-off attributes repeated across tests.
- Use `make()` when persistence is not needed, `create()` when it is, `has()` / `for()` for relations, `sequence()` for variants.
- Reset state with the trait the project already uses (`RefreshDatabase`, `DatabaseTransactions`, ...).

```php
$owner   = User::factory()->create();
$product = Product::factory()->for($owner)->outOfStock()->create();
```

## Fakes for side effects

Fake the boundary, assert what was sent. Do not mock your own classes unless you must.

| Side effect | Fake | Assertion |
|-------------|------|-----------|
| Outgoing HTTP | `Http::fake([...])` | `Http::assertSent(...)` |
| Mail | `Mail::fake()` | `Mail::assertSent(...)` / `assertQueued` |
| Queue | `Queue::fake()` | `Queue::assertPushed(...)` |
| Notifications | `Notification::fake()` | `Notification::assertSentTo(...)` |
| Files | `Storage::fake('disk')` | `Storage::disk('disk')->assertExists(...)` |
| Events | `Event::fake([Only::class])` | `Event::assertDispatched(...)` |

Cover the failure path of an external call too (error status, timeout), not only the success.

```php
Http::fake(['api.example.com/*' => Http::response(['error' => 'declined'], 402)]);
```

## Authorization tests

For every endpoint that reads or changes protected data, test at least:

- guest: redirect to login (web) or 401 (JSON)
- authenticated user who does not own the resource, or lacks the permission: 403
- the allowed user: success

```php
$this->actingAs($intruder)->deleteJson("/api/products/{$product->id}")->assertForbidden();
```

Also check that the denied request left the database unchanged (`assertDatabaseHas` for the original row).

## Validation and HTTP/JSON tests

- Assert validation with `assertSessionHasErrors([...])` (web) or `assertJsonValidationErrors([...])` (JSON), one case per rule that matters.
- For JSON endpoints use `getJson`/`postJson` and assert status, `assertJsonPath`, and `assertJsonStructure` for the shape clients depend on.
- Command tests: `$this->artisan('name')->expectsOutput(...)->assertExitCode(0)`.

## Habits

- One behaviour per test; the name says it: `test_guests_cannot_create_products`.
- Tests are independent: no order, no shared leftover state.
- Cover edge cases and permission boundaries before happy-path variations.
- Do not couple tests to HTML structure; assert on data, status and messages.
- Do not aim at a coverage number. A test that protects a behaviour is worth more than a line that is merely executed.

## Report

When done, say which tests you added, that you saw them fail first, and the final result of the full run.
