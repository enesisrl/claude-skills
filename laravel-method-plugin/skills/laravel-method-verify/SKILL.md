---
name: laravel-method-verify
description: >
  Pre-merge and pre-deploy verification of a Laravel project, in ordered phases: environment,
  Composer, Pint, PHPStan/Psalm, tests, composer audit, migrations, release readiness, scheduler
  and queue. Use before opening a pull request, after a large refactor or dependency upgrade, or
  before a deploy. Italiano: "verifica prima del merge", "controlli pre-deploy".
metadata:
  origin: "Rewritten from ECC skills/laravel-verification (MIT, affaan-m/ECC); see THIRD_PARTY_NOTICES.md"
---

# Laravel verification

Run the phases in order and report the outcome of each. Project rules in the project's `CLAUDE.md` come first: if it forbids or replaces a command below, follow the project.

## Rules of the loop

- **Phases 1 and 2 stop everything.** If the environment or Composer fails, report it and do not run the rest.
- Run only the tools the project has (`composer.json`, `vendor/bin/`). A missing tool is "not configured", not a failure; say so.
- Run the commands yourself and read the output. Never report a phase as passed without having seen it pass.
- Do not fix anything while verifying unless asked: report first.

## Phase 1 — Environment

```bash
php -v && composer --version && php artisan --version
```

- `.env` exists and the keys the app needs are set.
- For a production or staging target: `APP_DEBUG=false` and `APP_ENV` matches the target.
- With Sail, prefix with `./vendor/bin/sail`.

## Phase 2 — Composer

```bash
composer validate
composer dump-autoload -o
```

## Phase 3 — Style and static analysis

```bash
vendor/bin/pint --test
vendor/bin/phpstan analyse    # or vendor/bin/psalm, whichever the project uses
```

`pint --test` only reports. Do not run Pint without `--test` here.

## Phase 4 — Tests

```bash
php artisan test
```

Report counts (passed, failed, skipped). Do not add a coverage threshold: coverage is only reported if the project already tracks it.

## Phase 5 — Dependencies

```bash
composer audit
```

Report advisories with package, installed version and fixed version if given.

## Phase 6 — Migrations

```bash
php artisan migrate:status
php artisan migrate --pretend
```

- Read the SQL of every pending migration. Flag destructive ones (drop, rename, type change, `NOT NULL` on filled tables).
- Check `down()` exists and does what it should; flag irreversible data loss and ask for a backup plan.
- `--pretend` shows SQL without running it. Do not run `migrate` itself as part of verification.

## Phase 7 — Release readiness

```bash
php artisan config:cache
php artisan route:cache
php artisan view:cache
```

- These must succeed with the production configuration (they fail on closures in routes or `env()` outside config).
- Do **not** run `php artisan optimize:clear` or `cache:clear` as a habit: they empty the application cache, which some projects depend on (for example cached translations). Check the project's `CLAUDE.md` before clearing anything; if unsure, ask.
- `storage/` and `bootstrap/cache/` must be writable on the target.
- `config:cache` leaves the configuration cached and can skew any test run after it (the tests may then run against the development database). If you test again after this phase, run `php artisan config:clear` first.

## Phase 8 — Scheduler and queue

```bash
php artisan schedule:list
php artisan queue:failed
```

- With Horizon: `php artisan horizon:status`.
- Backlog check without processing: `php artisan queue:monitor default --max=100`.
- Do not dispatch test jobs or run workers unless the user asks, and never on production.

## Output

End with a table, one row per phase:

| Phase | Result | Notes |
|-------|--------|-------|
| 1 Environment | pass / fail / n.a. | ... |
| 2 Composer | | |
| 3 Style / static analysis | | |
| 4 Tests | | |
| 5 Dependencies | | |
| 6 Migrations | | |
| 7 Release readiness | | |
| 8 Scheduler / queue | | |

Then one line: **ready**, **ready with warnings** (list them) or **blocked** (which phase and why).
