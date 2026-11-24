# Phase 3 — Vulnerability scanning

Objective: systematic, tool-assisted detection — then correlate with source.

## 3.1 Automated web scanning (nuclei + nuclei-templates)

```bash
nuclei -u http://localhost:8080 -t exposures/ -t misconfiguration/ -t http/ -o "$TMPDIR/lab/nuclei-backend.txt"
nuclei -u http://localhost:8081 -t exposures/ -t misconfiguration/ -o "$TMPDIR/lab/nuclei-keycloak.txt"
```

Treat every hit as a *hypothesis*, not a finding: confirm each one manually in Burp
before recording it.

## 3.2 Injection scanning (sqlmap)

```bash
sqlmap -u "http://localhost:8080/api/products?search=test" --batch --dbs
sqlmap -u "http://localhost:8080/api/login" --data='{"username":"admin*","password":"x"}' \
  -H 'Content-Type: application/json' --method POST --batch --dbs
```

Once DB access is confirmed, move straight to data extraction (Phase 4) but keep
the scan output as evidence.

## 3.3 Contract / state fuzzing (Schemathesis)

```bash
schemathesis run targets/go-backend/openapi.yaml --base-url http://localhost:8080 --stateful=links
```

Flag 5xx responses and contract violations; each one indicates fragile input
handling to verify manually.

## 3.4 SAST (semgrep) + bundle analysis (source-map-explorer)

```bash
cd targets/angular-app && semgrep scan --config auto src/ -o "$TMPDIR/lab/semgrep-angular.json" --json
cd targets/go-backend  && semgrep scan --config auto .   -o "$TMPDIR/lab/semgrep-go.json"      --json
cd targets/angular-app && npm install && npm run build && npx source-map-explorer dist/lab-angular-app/browser/main.*.js
```

Map each semgrep finding to a black-box result:

| Source finding | Expected black-box evidence |
|---|---|
| concatenated SQL in `main.go` | sqlmap dumps tables (3.2) |
| `exec.Command("sh", "-c", …)` | `/api/ping?host=;id` RCE |
| `http.Get(userInput)` | `/api/fetch?url=` SSRF |
| `[innerHTML]` in the SPA | stored/reflected XSS |
| `secrets.ts` + `.js.map` | secrets visible in bundle (source-map-explorer) |

## Exit criteria

A list of candidate vulnerabilities, each with an automated signal and a manual
confirmation (or an explicit "false positive" note). Unconfirmed = not yet a finding.
