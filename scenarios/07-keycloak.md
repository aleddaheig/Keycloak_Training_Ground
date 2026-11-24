# 07 — Keycloak (reference 26.6.7) + kcadm.sh (26.6.7)

Goal: learn the Keycloak admin/attack surface — realm discovery, client config
audit, token issuance, and admin-CLI automation.

## Reference endpoints (realm `lab`)

```bash
curl -s http://localhost:8081/realms/lab/.well-known/openid-configuration | jq .
curl -s http://localhost:8081/realms/lab/protocol/openid-connect/certs | jq .keys
curl -s http://localhost:8081/realms/lab/protocol/saml/descriptor
```

Admin console: `http://localhost:8081/admin` (master realm, `admin`/`admin`).
Account console for a user: `http://localhost:8081/realms/lab/account`.

## Misconfiguration audit checklist

Walk the admin console (or kcadm below) and confirm each intentional weakness:

1. **Open registration** — realm `lab` has `registrationAllowed: true`.
2. **Brute-force protection off** — `bruteForceProtected: false` (no lockout).
3. **Long-lived tokens** — `accessTokenLifespan: 36000`, idle/max SSO timeouts huge.
4. **`spa-app` (public client)** — `redirectUris: ["*"]`, `webOrigins: ["*"]`,
   implicit flow enabled, **no PKCE**.
5. **`api-client` (confidential)** — secret `weak-secret` (guessable), service
   account enabled, `fullScopeAllowed: true`.
6. **`saml-app`** — unsigned assertions (`saml.assertion.signature=false`).
7. **Weak demo passwords** — `admin`, `alice`, `bob`, `mfa-user`, `webauthn-user`
   all use `password`.

## kcadm.sh (26.6.7)

kcadm runs *inside* the Keycloak container. Authenticate to the master realm:

```bash
docker exec lab-keycloak /opt/keycloak/bin/kcadm.sh config credentials \
  --server http://localhost:8080 --realm master --user admin --password admin
```

Then enumerate (note: kcadm talks to `localhost:8080` inside the container):

```bash
# list realms / clients / users in the lab realm
docker exec lab-keycloak /opt/keycloak/bin/kcadm.sh get realms
docker exec lab-keycloak /opt/keycloak/bin/kcadm.sh get clients -r lab
docker exec lab-keycloak /opt/keycloak/bin/kcadm.sh get users -r lab
docker exec lab-keycloak /opt/keycloak/bin/kcadm.sh get users -r lab --offset 0 --limit 100 -q username=admin

# dump a client's full config (find the weak secret / wildcard redirects)
docker exec lab-keycloak /opt/keycloak/bin/kcadm.sh get clients -r lab -q clientId=api-client
docker exec lab-keycloak /opt/keycloak/bin/kcadm.sh get clients/$(docker exec lab-keycloak /opt/keycloak/bin/kcadm.sh get clients -r lab -q clientId=api-client --fields id -F value) -r lab

# issue a token for the confidential client (client-credentials grant)
docker exec lab-keycloak /opt/keycloak/bin/kcadm.sh get token \
  --server http://localhost:8080 --realm lab \
  --client api-client --secret weak-secret
```

The last command proves the weak secret is usable to mint service-account tokens —
the same thing OAUTHScan/token endpoints exploit.

## Keycloak-specific attack drills

- **Open redirect** — request the authorization endpoint with
  `client_id=spa-app&redirect_uri=https://evil.example&response_type=code` and note
  it is accepted (wildcard redirect URI).
- **JWT inspection** — mint a token via the authorization-code flow, then decode it
  in JWT Editor / jwt_tool (scenarios 02 and 09). Keycloak signs RS256; test the
  RS256→HS256 confusion hypothesis against the realm's public JWKS.
- **SAML** — pull the metadata and follow scenario 02 (SAML Raider) for the
  unsigned-assertion test.
- **MFA** — log in as `mfa-user` to trigger the forced TOTP setup, and as
  `webauthn-user` for WebAuthn (scenario 09).

Expected findings: all seven misconfigurations above, plus a service-account token
minted from the guessable client secret.
