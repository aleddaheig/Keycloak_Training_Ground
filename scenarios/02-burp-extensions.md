# 02 — Burp extensions (Autorize, JWT Editor, SAML Raider, OAUTHScan, Param Miner, Turbo Intruder)

All of these run inside Burp (Extensions → BApp Store). Load them, then follow the
drills. They target the backend and Keycloak.

## Autorize (1.9.4)

Autorize replays each request with lower-privilege contexts and flags when the
response is unexpectedly identical.

1. Get two tokens from `POST /api/login`:
   - high: `admin`/`password`
   - low: `alice`/`password`
2. In Autorize → Configuration set the *enforced* cookie/header. This lab uses
   `Authorization: Bearer <low-priv token>`.
3. Browse the app logged in as `admin` (or script the endpoints), and let Autorize
   replay them with the `alice` token and with no token.
4. Watch for **"Bypassed!"** on:
   - `GET /api/order/{id}` and `GET /api/users/{id}` (IDOR — no per-user check)
   - `GET /api/admin/users` (header-based gate, not token-based)

Expected finding: broken object-level authorization on users and orders.

## JWT Editor (2.6.2)

1. Capture the JWT returned by `POST /api/login` (Burp Proxy or just
   `curl -s -X POST localhost:8080/api/login -H 'Content-Type: application/json' -d '{"username":"admin","password":"password"}'`).
2. Send `GET /api/profile` with `Authorization: Bearer <token>` to Repeater, and
   attach the JWT via the JWT Editor tab.
3. Drills:
   - **alg:none** — set `alg` to `none`, empty signature, send → accepted (backend
     trusts `alg`).
   - **Weak HS256 secret** — the secret is `sup3rs3cr3t` (leaked at `/api/config`).
     Sign a forged token with `role: admin` and it verifies.
   - **Key confusion** — load the Keycloak realm RS256 key
     (`curl http://localhost:8081/realms/lab/protocol/openid-connect/certs`) into
     JWT Editor, then test RS256→HS256 confusion against the *backend* to see that
     it only accepts HS256 — a good comparison drill.

Expected findings: alg=none acceptance, weak symmetric secret, algorithm-confusion
awareness.

## SAML Raider (2.5.2)

1. Keycloak serves SAML metadata at
   `http://localhost:8081/realms/lab/protocol/saml/descriptor`. Open it and note the
   single sign-on endpoint and the `saml-app` client.
2. Kick off a SAML login to `saml-app` (POST the authn request to the SSO endpoint,
   or use the realm's account console login flow with `saml-app`'s `redirect_uri`).
3. Capture the returned SAML response with Burp and open it in SAML Raider to
   inspect the assertion.
4. Because `saml-app` has `saml.assertion.signature=false` (unsigned assertions),
   practice: strip the signature, change `username`/roles, re-encode, and resubmit —
   the classic XML Signature Wrapping / unsigned-assertion replay.

Expected findings: unsigned SAML assertions allowing identity/role tampering.

## OAUTHScan (1.2)

OAUTHScan crawls and probes OIDC/OAuth endpoints for common misconfigurations.

1. Point it at the Keycloak discovery document:
   `http://localhost:8081/realms/lab/.well-known/openid-configuration`.
2. Run its authorization-code and implicit-flow checks against the `spa-app` client
   (public, `redirect_uris: ["*"]`, implicit flow enabled).
3. Look for:
   - open-redirect via `redirect_uri=https://evil.example` (accepted because of `*`)
   - token leakage in `response_type=token` (implicit flow enabled)
   - missing PKCE on the public client.

Expected findings: wildcard redirect URI / open redirect, implicit-flow token
exposure, absent PKCE.

## Param Miner (1.59)

Param Miner brute-forces hidden parameters and headers.

1. In Burp, right-click `GET /api/users` → Extensions → Param Miner → Guess params.
   It should discover `include` (the backend adds the `password` column when
   `include=password` is present).
2. Right-click `GET /api/admin/users` → Guess headers. It should discover
   `X-Admin` (the admin gate).
3. Confirm manually:
   - `GET /api/users?include=password`
   - `GET /api/admin/users` + `X-Admin: true`

Expected findings: hidden `include` parameter, hidden `X-Admin` header.

## Turbo Intruder (2.0.1)

Turbo Intruder is for fast, scriptable brute-force / race testing.

1. Right-click `POST /api/login` → Extensions → Turbo Intruder.
2. Use a script that iterates `targets/db/wordlist.txt` as the password for
   `admin` and flags responses that return a `token` (HTTP 200) instead of 401.
3. Also brute-force numeric IDs on `GET /api/order/%s` (1..1000) and count how many
   return 200 — demonstrating the lack of rate limiting and the IDOR surface.

Expected findings: no rate limiting/account lockout on login, enumerable order IDs.
