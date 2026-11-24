# Phase 7 — Reporting

Objective: turn the lab's findings into a professional, reproducible report.

## Structure

1. **Executive summary** — 3–5 sentences: what was tested, the headline risk
   (SQLi → full DB, broken authz, weak IdP config), and the top recommendations.
2. **Scope & methodology** — the phase list above, tool versions (from the tool
   table), and timebox.
3. **Findings** — one section per vulnerability, ordered by severity
   (Critical → High → Medium → Low → Informational).

## Finding template

```
Title:        SQL injection in GET /api/products (search parameter)
Severity:     Critical
Location:     http://localhost:8080/api/products?search=<payload>
Root cause:   User input concatenated into SQL (targets/go-backend/main.go)
Evidence:
  Request:  GET /api/products?search=' OR '1'='1 --
  Impact:   full table dump (users, orders, api_keys) via sqlmap --dump
  SAST:     semgrep rule <rule-id> flags the same concatenation
Reproduction: (copy-paste steps)
Remediation: parameterized queries / ORM; input allow-listing
```

## Correlation table (SAST ↔ DAST)

Fill this in for every finding to show the two tool families agree:

| Finding | DAST evidence | SAST/source evidence |
|---|---|---|
| SQLi (`/api/products`, `/api/login`) | sqlmap dump | semgrep concat-SQL |
| RCE (`/api/ping`) | `;id` output | semgrep `exec.Command` |
| SSRF (`/api/fetch`) | internal fetch | semgrep `http.Get` |
| IDOR (`/api/order/{id}`) | Autorize "Bypassed" | manual code review |
| XSS (product descriptions) | `onerror` fires | semgrep `[innerHTML]` |
| Hardcoded secrets | `.map` / `/api/config` | semgrep `secrets.ts` |
| Weak IdP config | OAUTHScan / kcadm | realm-export.json |

## Remediation summary

- Parameterized queries everywhere; drop the hidden `include=password` param and
  the `X-Admin` header gate in favor of real server-side authorization.
- Verify JWTs strictly (allow-list `alg`, strong secret, no `none`); don't ship
  secrets or source maps to the browser.
- Keycloak: exact redirect URIs, PKCE on public clients, rotate the `api-client`
  secret, enable brute-force protection, shorten token lifetimes, sign SAML
  assertions, disable open registration.

## Teardown

```bash
docker compose down -v --remove-orphans   # or: make clean
```

This wipes seeded data and Keycloak state, restoring a clean lab for the next run.
