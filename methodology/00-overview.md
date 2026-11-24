# Phase 0 — Setup, scope and rules of engagement

## Scope

| Target | In scope | Host |
|---|---|---|
| Angular SPA | full app + served bundles/source maps | http://localhost:4200 |
| Go backend | full API, incl. `/debug/pprof/` | http://localhost:8080 |
| Keycloak | realm `lab` (all clients/users), **not** master admin brute force | http://localhost:8081 |
| PostgreSQL | schema + data, direct connection allowed | localhost:5432 |

**Out of scope / rules:** everything is `localhost` and owned by you. Never point
subfinder/nuclei/testssl.sh at third-party hosts. No DoS, no resource-exhaustion
against your own machine beyond what a tool naturally does.

## Pre-flight

```bash
docker compose up -d --build
docker compose ps          # all four services healthy/running
curl -s localhost:8080/api/health
curl -s localhost:8081/realms/lab/.well-known/openid-configuration | head -c 200
```

## Environment for the toolchain

1. Burp listening on `127.0.0.1:8080`, browser proxied to it, CA installed.
2. A working directory for artifacts (keep them out of the repo):

```bash
mkdir -p "$TMPDIR/lab" && cd "$TMPDIR/lab"     # all outputs land here
```

3. Baseline notes: record versions and timestamps of every run so findings can be
   reproduced (`tool --version`, `date -u`).

## Approach in one paragraph

Enumerate → map → scan → exploit → verify → report. Identity (Keycloak/OIDC/SAML)
and MFA are treated as first-class attack surfaces, not afterthoughts, because that
is the lab's focus. Always pair an automated signal with a manual confirmation in
Burp before you call it a finding.
