# Phase 5 — OIDC / SAML / identity

Objective: test Keycloak as an identity provider the way an OIDC/SAML assessment
would, and prove each misconfiguration.

## 5.1 Discovery & configuration audit (kcadm)

```bash
docker exec lab-keycloak /opt/keycloak/bin/kcadm.sh config credentials \
  --server http://localhost:8080 --realm master --user admin --password admin
docker exec lab-keycloak /opt/keycloak/bin/kcadm.sh get clients -r lab
docker exec lab-keycloak /opt/keycloak/bin/kcadm.sh get clients -r lab -q clientId=api-client
```

Audit against the checklist in `scenarios/07-keycloak.md`: registration open,
brute-force protection off, long-lived tokens, wildcard redirects, no PKCE, weak
client secret, unsigned SAML, weak user passwords.

## 5.2 OAuth/OIDC attacks (OAUTHScan)

Point OAUTHScan at `http://localhost:8081/realms/lab/.well-known/openid-configuration`
and test `spa-app`:

- **Open redirect** — authorization request with `redirect_uri=https://evil.example`
  accepted (wildcard).
- **Implicit flow** — `response_type=token` returns the access token in the URL
  fragment (no PKCE, no code exchange).
- **Client-credentials** — `api-client`/`weak-secret` mints a service-account token.

## 5.3 JWT on the realm (JWT Editor, jwt_tool)

Load the realm JWKS (`.../protocol/openid-connect/certs`). Decode a minted token;
test `alg:none` and RS256→HS256 confusion; note that Keycloak *rejects* these while
the lab's own Go backend *accepts* `alg:none` — the comparison is the lesson.

## 5.4 SAML (SAML Raider)

From the SAML descriptor, drive a login to `saml-app`, capture the response, and —
because assertions are unsigned — tamper with `username`/roles and replay. Prove
identity/role spoofing.

## 5.5 Conformance (OIDF Conformance Suite, self-hosted v5.3.4)

Register the lab OP and run OIDCC/OIDC-C profiles with `api-client`. The failures
it reports are the formal, spec-level statement of the same misconfigurations —
attach them to the report as evidence.

## Exit criteria

Every identity finding is demonstrated (token minted, redirect accepted, SAML
assertion tampered) and has a Keycloak-side fix note (e.g. "set redirect URIs to an
exact allowlist and enable PKCE").
