# Phase 2 — Mapping & enumeration

Objective: a precise map of endpoints, parameters, headers and trust boundaries —
without yet attacking.

## 2.1 Proxy-driven mapping (Burp + mitmproxy)

Walk the app manually with Burp capturing everything:

1. Browse the SPA, log in, search products, and open the admin panel (forge a JWT
   or log in as `admin`).
2. Inspect **HTTP history** to extract the real API contract (paths, methods,
   params, headers, cookies/tokens).
3. In mitmproxy, filter `~u /api/` and save flows for offline analysis
   (`mitmdump -r flows.mitm`).

Products of this step: the *observed* endpoints and the authentication material
(JWT bearer token, `X-Admin` header, cookies).

## 2.2 Directory & endpoint discovery (ffuf)

```bash
ffuf -u http://localhost:8080/FUZZ -w wordlist -mc all -fc 404
ffuf -u http://localhost:8080/api/FUZZ -w api-endpoints.txt -mc all -fc 404
```

Record every discovered route and test it with a harmless request to learn its
expected input/output (this is "spider + fingerprint", not yet fuzzing).

## 2.3 Hidden parameters & headers (Arjun, Param Miner)

```bash
arjun -u http://localhost:8080/api/users -m GET
```

In Burp, use Param Miner to guess params on `/api/users` and headers on
`/api/admin/users`. Record the discovered `include` param and `X-Admin` header —
they change the request surface for everything that follows.

## 2.4 Trust-boundary model

Draw (even roughly) the auth boundaries:

- **SPA ↔ backend**: unauthenticated calls, plus a client-side `isAdmin` gate that
  only hides UI.
- **Backend**: `/api/profile` trusts a JWT; `/api/admin/users` trusts an
  `X-Admin` header; `/api/users`, `/api/order/{id}` have no per-user check.
- **Keycloak ↔ clients**: `spa-app` (public, wildcard redirect), `api-client`
  (confidential, weak secret), `saml-app` (unsigned assertions).

Every boundary is a candidate for an authorization test (Phase 4) — note them now
so the tests are systematic rather than ad hoc.

## Exit criteria

A complete endpoint/param/header inventory plus the trust-boundary diagram.
Anything still unknown gets revisited in Phase 3 with scanners.
