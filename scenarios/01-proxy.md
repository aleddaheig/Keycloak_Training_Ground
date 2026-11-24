# 01 — Proxy (Burp Suite, mitmproxy)

Goal: put an intercepting proxy between your browser/CLI and the lab, map the
application, and manipulate requests.

## Burp Suite (2026.11.1)

### Setup

1. Open Burp, keep the default listener on `127.0.0.1:8080`.
2. Configure your browser to use `127.0.0.1:8080` (or use Burp's embedded browser).
3. Install the Burp CA (export from Proxy → Options → Import / export CA certificate)
   into your browser trust store, otherwise TLS sites will warn.
4. Add the lab to the target scope: `http://localhost:4200`, `http://localhost:8080`,
   `http://localhost:8081`.

### Walkthrough

1. **Map the app** — browse `http://localhost:4200`, log in as `admin`/`password`
   (or via the SQLi below), search products. Watch **Proxy → HTTP history** for the
   API calls the SPA makes (`/api/products`, `/api/login`, `/api/users?include=password`).
2. **Intercept & tamper** — turn on **Intercept**, then trigger a login in the SPA.
   Change the JSON body, e.g. `"username":"admin","password":"password"` →
   `"username":"admin' OR '1'='1","password":"x"`, forward, and observe the token
   you get back.
3. **Repeater drills** (send any request to Repeater and iterate):
   - IDOR: `GET /api/order/1` … `GET /api/order/4` → leaked card numbers.
   - IDOR: `GET /api/users/1` … `GET /api/users/4` → `secret` field.
   - Hidden param: `GET /api/users?include=password` → plaintext passwords.
   - Header authz bypass: `GET /api/admin/users` with and without `X-Admin: true`.
   - SSRF: `GET /api/fetch?url=http://db:5432` and `url=http://keycloak:8080/realms/lab`.
   - Command injection: `GET /api/ping?host=127.0.0.1; id`.
   - Path traversal: `GET /api/export?file=../../etc/passwd`.
4. **CORS check** — in Repeater add `Origin: http://evil.example` and confirm the
   response echoes it in `Access-Control-Allow-Origin` with credentials enabled.
5. **Sequencer** — capture several JWT tokens from `/api/login` and run Sequencer
   on the token body to see how random the session material is.
6. **Site map & report** — use **Target → Site map** to review everything you found;
   export issues as you go (this feeds `../methodology/07-reporting.md`).

Expected findings: SQLi, IDOR, hidden param, header-based authz bypass, SSRF, RCE,
path traversal, permissive CORS, info disclosure.

## mitmproxy (12.3.1)

mitmproxy is the CLI equivalent and is also the lab's *rate limiter/observer*.

### Interactive interception

```bash
mitmweb --listen-port 8082        # web UI on http://127.0.0.1:8081
# or
mitmproxy --listen-port 8082
```

Point the browser/CLI at `127.0.0.1:8082`, install the mitm CA
(`~/.mitmproxy/mitmproxy-ca-cert.pem`), and watch flows. Useful keys: `f` filter,
`i` set intercept filter, `w` save flows, `a` resume.

### Reverse-proxy mode (API only, no browser)

```bash
mitmproxy --mode reverse:http://localhost:8080 --listen-port 8082
```

Now `curl http://localhost:8082/api/config` proxies to the backend and logs the flow.
Use this when you want to observe/tamper API traffic from scripts.

### CLI automation

```bash
# replay a saved flow file
mitmdump -r flows.mitm
# script addons live in ~/.mitmproxy/addons or passed with -s
mitmproxy -s my_addon.py
```

### Drill

- Filter with `~u /api/` and `~q` to isolate API traffic.
- Use `edit` on a request (`e`) to change the `X-Admin` header or the login body.
- Write a tiny addon that prints every request containing `token=` or `password=`
  to practice passive secret detection.

Expected findings: same request/response surface as Burp, but scriptable — useful
for building a repeatable traffic-capture pipeline that feeds nuclei/sqlmap later.
