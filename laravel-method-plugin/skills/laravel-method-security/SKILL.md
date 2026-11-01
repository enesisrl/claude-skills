---
name: laravel-method-security
description: >
  Security checklist for reviewing or writing Laravel code: mass assignment, raw SQL, Blade XSS,
  CSRF, file uploads, rate limiting, sessions, secrets, dependencies, authorization with
  policies and gates. Written for the current slim skeleton (Laravel 11+). Use when reviewing a
  controller, form, upload or API for security. Italiano: "controlla la sicurezza", "review di
  sicurezza Laravel".
metadata:
  origin: "Condensed and rewritten from ECC skills/laravel-security and rules/php/security.md (MIT, affaan-m/ECC); see THIRD_PARTY_NOTICES.md"
---

# Laravel security checklist

A checklist, not a tutorial. For each area: what to look for, what is acceptable. Report findings with `file:line`, why it is exploitable, and the fix. If Laravel Boost is installed, use its documentation search to confirm an API against the project's Laravel version.

The project's own conventions (in its `CLAUDE.md`) take precedence. Middleware, exception handling and routing in Laravel 11+ are configured in `bootstrap/app.php`, not in `app/Http/Kernel.php`. Policies are auto-discovered; there is no `$policies` array to maintain unless the project registers them by hand.

## Mass assignment

- Flag `$guarded = []` and `Model::create($request->all())` / `update($request->all())`.
- Expect an explicit `$fillable` and writes from `$request->validated()` or `$request->safe()->only([...])`.
- Never let the client set `role`, `is_admin`, `user_id`, owner or tenant columns.

## SQL

- Eloquent and the query builder bind parameters. Review every `DB::raw`, `whereRaw`, `selectRaw`, `orderByRaw`, `havingRaw`, `DB::statement`, `DB::select` for user input.
- Raw fragments must use bindings (`whereRaw('price > ?', [$min])`).
- Column names and sort directions cannot be bound: compare them with an allow-list.

## Output escaping (XSS)

- `{{ }}` escapes; `{!! !!}` does not. Each `{!! !!}` needs a reason and a source you control or a sanitiser.
- Check values placed in `<script>`, inline event handlers, `href`/`src` (a `javascript:` URL), and `@json` use.
- Do not echo user input in JSON that is rendered as HTML by the client.

## CSRF

- Web routes use the CSRF middleware by default; forms need `@csrf`, and spoofed methods need `@method`.
- Flag entries in the CSRF exclusion list (`validateCsrfTokens(except: [...])` in `bootstrap/app.php`) that are not webhooks verified by a signature.
- API routes with token auth do not use cookies for auth; if they do, CSRF applies.

## Validation

- Every action that takes input validates it (FormRequest or `$request->validate`), with types, ranges and `exists`/`unique` where relevant.
- Flag `$request->all()` and `$request->input()` reaching the database without validation.

## Authorization

- Authentication does not imply permission: check ownership or role on every read and write of protected data (policy, gate, or an explicit scoped query).
- Flag routes that load a model by id without checking the user can access it (IDOR). Prefer queries scoped to the user, or `authorize()` / `Gate::authorize` / `can` middleware.
- Admin-only routes must be behind middleware, not hidden only by the UI.

## File uploads

- Validate `file`, allowed `mimes`/`mimetypes` (or `image`), and `max` size.
- Never trust the client's file name or extension; store with a generated name (`store()` / `hashName()`).
- Keep uploads outside the web root or on a non-executable disk; serve private files through an authorised route or signed URL.
- Check paths built from user input (path traversal) before `Storage` or file functions.

## Rate limiting and brute force

- Throttle login, password reset, OTP, registration, and any expensive or enumerating endpoint (`RateLimiter::for` + `throttle:` middleware).
- Responses must not reveal whether an account exists.

## Sessions and authentication

- Regenerate the session id after login and on privilege change; invalidate the session and regenerate the token on logout.
- Passwords are hashed with `Hash::make` (never MD5/SHA1); do not roll your own crypto.
- Cookies: `secure` and `http_only` on HTTPS; reasonable `same_site`.
- Tokens (API, reset, signed links) have an expiry and are not logged.

## Secrets and configuration

- `.env` is not in version control; secrets are not in committed config, code, logs or error pages.
- `env()` is read only inside `config/*.php`; code uses `config()`.
- Production: `APP_DEBUG=false`, HTTPS enforced, `APP_KEY` set.
- Behind a load balancer, trusted proxies are set with `$middleware->trustProxies(at: [...])` in `bootstrap/app.php`. There is no `trusted_proxies` key in `config/app.php`. Trusting `'*'` is acceptable only when the app is reachable solely through the proxy.

## Response headers

- Do not add `X-XSS-Protection: 1; mode=block`: it is obsolete and OWASP advises leaving it unset or `0`. For XSS defence use output escaping and a Content-Security-Policy.
- Useful, if the project sets headers: `X-Content-Type-Options: nosniff`, `Referrer-Policy`, a frame policy (`frame-ancestors` or `X-Frame-Options`), HSTS on HTTPS.

## Dependencies

```bash
composer audit
```

- Review advisories; keep `composer.lock` in version control; check new packages for maintenance and trust before adding them.

## Dangerous functions

- Flag `eval`, `unserialize` on untrusted data, `shell_exec` / `exec` / `system` / `passthru` with user input, `extract` on request data, and open redirects (`redirect($request->input('url'))` without an allow-list).

## Report

Group findings as CRITICAL (exploitable now), HIGH (exploitable with conditions), MEDIUM (hardening). Say what you did not check.
