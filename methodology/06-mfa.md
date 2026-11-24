# Phase 6 — MFA testing (WebAuthn + TOTP)

Objective: exercise both MFA factors and find bypass/weakening opportunities.

## 6.1 TOTP (oathtool)

1. Log in as `mfa-user` (`password`) to trigger the forced `CONFIGURE_TOTP` setup.
2. Extract the base32 secret (from the `otpauth://` URI / QR; Burp may show it in
   the setup response).
3. Generate and confirm codes:

```bash
oathtool --totp -b "BASE32SECRET"
oathtool --totp -b --verbose "BASE32SECRET"
```

4. Finish setup, then satisfy the login challenge with the next code.

Test for weaknesses: secret exposure in the setup flow, missing rate-limit on code
attempts, and whether the code is tied to the session properly.

## 6.2 WebAuthn (python-fido2)

1. Log in as `webauthn-user` (`password`) to reach `webauthn-register`.
2. Using `python-fido2`, act as the authenticator: parse the
   `PublicKeyCredentialCreationOptions`, create an ES256 keypair, and return the
   attestation response to Keycloak.
3. Complete a subsequent login by signing the assertion challenge.

Test for weaknesses: `userVerification` requirements, `rpId` handling, and whether
a phishing domain could be accepted (`rpId` confusion).

## 6.3 MFA bypass review (Burp)

With Burp open, walk each MFA flow and ask:

- Can the MFA step be skipped by requesting the post-MFA endpoint directly?
- Are MFA codes/`sid`/`auth_session_id` reused across steps (session fixation)?
- Is there a fallback (recovery codes, email) that is weaker than the primary factor?
- Does a forced re-login skip MFA (e.g. after password reset)?

## Exit criteria

Both MFA flows are completed end-to-end, and any bypass/weakening is either proven
or explicitly ruled out with evidence.
