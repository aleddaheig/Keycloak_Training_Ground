# 04 — Fuzzing (ffuf, Arjun, Schemathesis)

Goal: find hidden endpoints, hidden parameters, and contract violations on the Go
backend.

## ffuf (v2.3.0)

### Directory/file discovery

Use a small wordlist (e.g. the one in `targets/db/wordlist.txt` plus common path
words). Discover backend routes:

```bash
ffuf -u http://localhost:8080/FUZZ -w targets/db/wordlist.txt -mc all -fc 404
ffuf -u http://localhost:8080/FUZZ -w /usr/share/seclists/Discovery/Web-Content/common.txt -mc all -fc 404
```

Expected: `/api`, `/debug`, and (if you add them to the wordlist) `/actuator`-style
look-alikes. Then recurse into `/api`:

```bash
ffuf -u http://localhost:8080/api/FUZZ -w /usr/share/seclists/Discovery/Web-Content/api/api-endpoints.txt -mc all -fc 404
```

Expected: `users`, `products`, `login`, `profile`, `orders`, `order`, `admin`,
`fetch`, `ping`, `export`, `upload`, `config`, `source`, `.env`.

### Exposed source maps on the SPA

```bash
ffuf -u http://localhost:4200/FUZZ -w /usr/share/seclists/Discovery/Web-Content/raft-small-files.txt -e .js,.map
```

Expected: `main.*.js` and `main.*.js.map` — confirm the source-map leak.

## Arjun (2.2.7)

Arjun discovers valid HTTP parameters that aren't obvious:

```bash
arjun -u http://localhost:8080/api/users -m GET
arjun -u http://localhost:8080/api/products -m GET
arjun -u http://localhost:8080/api/login -m POST
```

Expected: `include` on `/api/users` (the hidden param), `search` on `/api/products`,
`username`/`password` on `/api/login`.

## Schemathesis (4.33.4)

Schemathesis loads an OpenAPI contract and fuzzes it against the live server,
finding 5xx crashes and contract violations.

```bash
schemathesis run targets/go-backend/openapi.yaml --base-url http://localhost:8080
# or stateful, more thorough:
schemathesis run targets/go-backend/openapi.yaml --base-url http://localhost:8080 --stateful=links
```

Expected: 500 responses on `/api/users/{id}` when `id` is a non-integer (the
implementation passes it straight into SQL / the IDOR handler), plus unexpected
status codes vs the documented contract. This proves the API's input handling is
fragile — follow up manually with Burp/sqlmap on the flagged operations.
