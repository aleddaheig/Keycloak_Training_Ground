# 06 — SAST & frontend analysis (semgrep, source-map-explorer)

Goal: find vulnerabilities in the Angular SPA and Go backend from source/bundles,
before (or instead of) black-box testing.

## semgrep (1.185.0)

### Scan the Angular source

```bash
cd targets/angular-app
semgrep scan --config auto src/
semgrep scan --config p/javascript --config p/secrets --config p/typescript src/
```

Expected findings in `src/app/`:

- `secrets.ts` — hardcoded AWS key/secret, JWT secret, DB URL, client secret
  (generic.secrets.* rules)
- `app.component.html` — `[innerHTML]` XSS sink (p/javascript `dom.innerHtml`)
- `auth.service.ts` — `atob`/unverified JWT decode (trusting client data)
- `api.service.ts` — hardcoded API key accessor

### Scan the Go backend

```bash
cd targets/go-backend
semgrep scan --config auto .
semgrep scan --config p/golang .
```

Expected findings:

- string-concatenated SQL in `main.go` (`/api/login`, `/api/products`) — SQLi rules
- `exec.Command("sh", "-c", ...)` with user input — command injection rules
- `http.Get(userInput)` — SSRF rules
- path traversal via naive file concatenation

### Triage drill

`semgrep scan --config auto --json > semgrep.json`, then map each finding to the
black-box evidence you already gathered (e.g. the SQLi semgrep flags on
`/api/products` matches the sqlmap dump from scenario 05). This is the SAST↔DAST
correlation step from `../methodology/07-reporting.md`.

## source-map-explorer (2.5.3)

The SPA deliberately ships `.js.map` files (see `targets/angular-app/angular.json`:
`"sourceMap": true` in the production config). Two ways to use the tool:

### From a local build

```bash
cd targets/angular-app
npm install
npm run build                 # or: npx ng build --configuration production
npx source-map-explorer dist/lab-angular-app/browser/main.*.js
```

### From the running site (no local build)

```bash
curl -s http://localhost:4200/main.js -o /tmp/main.js          # adjust to the hashed name
curl -s http://localhost:4200/main.js.map -o /tmp/main.js.map
npx source-map-explorer /tmp/main.js --json
```

Both routes reconstruct the original TypeScript, exposing `secrets.ts`,
`auth.service.ts`, and the exact application logic. This is the tool's double role
in the lab:

1. **Attacker view** — an attacker with the `.map` can read the whole client source.
2. **Blue-team/bundle analysis** — find which dependencies dominate bundle size.

Expected finding: `secrets.ts` (all hardcoded secrets), the client-side auth logic,
and confirmation that sensitive code ships to the browser un-minified.
