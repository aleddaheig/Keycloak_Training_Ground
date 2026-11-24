# Security Sandbox / Training Ground

A self-contained, intentionally vulnerable training lab to practice the tooling
listed below. It ships **vulnerable targets only** — a misconfigured **Keycloak**
OIDC/SAML IdP, a vulnerable **Angular** SPA, a vulnerable **Go** REST backend and a
seeded **PostgreSQL** database. The pentesting tools themselves are *not* packaged
here: they run from your host (or your own tooling container) and point at the
exposed ports.

> ⚠️ **Do not expose this lab beyond localhost.** Every target contains real
> vulnerabilities on purpose. Run it on an isolated machine/VM or inside a lab
> network only.

## Target map

| Service | Host URL | Purpose / what it trains |
|---|---|---|
| Angular SPA | http://localhost:4200 | Semgrep (JS/TS), source-map-explorer, Burp/mitmproxy, JWT/OIDC flow, XSS, client-side auth bypass |
| Go backend | http://localhost:8080 | sqlmap (SQLi), ffuf/Arjun (param & endpoint fuzzing), nuclei, SSRF, RCE, IDOR, JWT attacks, Autorize |
| Keycloak | http://localhost:8081 (admin console `/admin`, realm `lab`) | OAUTHScan, SAML Raider, JWT Editor, jwt_tool, OIDF Conformance Suite, kcadm, fido2/oathtool (MFA) |
| PostgreSQL | localhost:5432 (`sandbox`/`password`) | sqlmap direct-DB, hashcat (captured hashes), credential reuse |

Default credentials (all intentionally weak):
- Keycloak admin: `admin` / `admin`
- Keycloak demo users: `admin` / `password`, `alice` / `password`, `bob` / `password`, `mfa-user` / `password`
- PostgreSQL: `sandbox` / `password`

## Quick start

```bash
docker compose up -d --build     # or: make up
docker compose ps
```

Wait until all four services report healthy/running, then:

```bash
curl http://localhost:8080/api/config      # backend leaks its own config
curl http://localhost:8081/realms/lab/.well-known/openid-configuration
open http://localhost:4200
```

## What's inside

```
.
├── docker-compose.yml        # orchestration + ports
├── Makefile                  # up/down/build/logs helpers
├── targets/
│   ├── go-backend/           # vulnerable REST API (Go + lib/pq)
│   ├── angular-app/          # vulnerable Angular 17 SPA (exposed source maps)
│   ├── keycloak/             # realm export with intentional misconfigurations
│   └── db/                   # PostgreSQL schema + seed data
├── scenarios/                # one file per tool AREA, every tool has concrete commands
└── methodology/              # adapted pentest approach, phase by phase
```

## Tool coverage

The scenarios in [`scenarios/`](scenarios/) map each of the following tools to a
concrete target, command and expected finding:

**Proxy** Burp Suite, mitmproxy · **Burp extensions** Autorize, JWT Editor, SAML
Raider, OAUTHScan, Param Miner, Turbo Intruder · **Recon** nmap, subfinder, httpx,
katana, testssl.sh · **Fuzz** ffuf, Arjun, Schemathesis · **Vuln scan** nuclei,
nuclei-templates, sqlmap · **SAST** semgrep, source-map-explorer · **Keycloak**
Keycloak (reference), kcadm.sh · **Cracking** hashcat · **OIDC** jwt_tool, OIDF
Conformance Suite · **MFA** python-fido2, oathtool.

See [`scenarios/README.md`](scenarios/README.md) for the index and
[`methodology/README.md`](methodology/README.md) for the end-to-end approach.
