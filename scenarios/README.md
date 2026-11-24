# Training scenarios — index

Each file groups the tools by area (matching the tool table) and gives concrete
commands against the running lab. Start the lab first:

```bash
docker compose up -d --build
```

Then work through the files in any order. Recommended order for a full
methodology pass is in `../methodology/README.md`.

| File | Tools | Main target(s) |
|---|---|---|
| [01-proxy.md](01-proxy.md) | Burp Suite, mitmproxy | SPA (4200), backend (8080), Keycloak (8081) |
| [02-burp-extensions.md](02-burp-extensions.md) | Autorize, JWT Editor, SAML Raider, OAUTHScan, Param Miner, Turbo Intruder | backend + Keycloak |
| [03-recon.md](03-recon.md) | nmap, subfinder, httpx, katana, testssl.sh | all services |
| [04-fuzzing.md](04-fuzzing.md) | ffuf, Arjun, Schemathesis | backend |
| [05-vuln-scan.md](05-vuln-scan.md) | nuclei (+ templates), sqlmap | backend, DB |
| [06-sast.md](06-sast.md) | semgrep, source-map-explorer | Angular/Go source |
| [07-keycloak.md](07-keycloak.md) | Keycloak (reference), kcadm.sh | Keycloak |
| [08-cracking.md](08-cracking.md) | hashcat | hashes.txt, captured hashes, JWT secret |
| [09-oidc-mfa.md](09-oidc-mfa.md) | jwt_tool, OIDF Conformance Suite, python-fido2, oathtool | backend JWT + Keycloak OIDC/MFA |

Common lab facts (see root `README.md` for the full map):

- Backend: `http://localhost:8080` — demo users `admin`/`password`, `alice`/`password`,
  `bob`/`hunter2`, `guest`/`guest` (plaintext in Postgres).
- SPA: `http://localhost:4200` — ships hardcoded secrets and exposed `.js.map`.
- Keycloak: `http://localhost:8081` — admin `admin`/`admin`, realm `lab`,
  demo users `admin`, `alice`, `bob`, `mfa-user`, `webauthn-user` (all `password`).
- Postgres: `localhost:5432` — `sandbox`/`password`, db `sandbox`.
- Lab-only tooling assumption: no traffic ever leaves `localhost`; keep DNS/fuzzing
  targets local.
