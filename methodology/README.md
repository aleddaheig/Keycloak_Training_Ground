# Pentest methodology — lab edition

This is the adapted end-to-end approach for the sandbox. It follows a standard
web/API/identity assessment but is tuned to *this* lab's targets and to the tool
set (Burp + mitmproxy, the six Burp extensions, the recon/fuzz/scan toolchain,
SAST, Keycloak, hashcat, and the OIDC/MFA tools).

| Phase | Doc | Main tools |
|---|---|---|
| 0. Setup & scope | [00-overview.md](00-overview.md) | — |
| 1. Reconnaissance | [01-reconnaissance.md](01-reconnaissance.md) | nmap, subfinder, httpx, katana, testssl.sh |
| 2. Mapping & enumeration | [02-mapping.md](02-mapping.md) | Burp, mitmproxy, ffuf, Arjun, Param Miner |
| 3. Vulnerability scanning | [03-vuln-scanning.md](03-vuln-scanning.md) | nuclei, sqlmap, Schemathesis, semgrep, source-map-explorer |
| 4. Exploitation | [04-exploitation.md](04-exploitation.md) | sqlmap, Turbo Intruder, Burp Repeater, jwt_tool, hashcat |
| 5. OIDC/SAML & identity | [05-oidc.md](05-oidc.md) | OAUTHScan, JWT Editor, SAML Raider, jwt_tool, kcadm, OIDF Suite |
| 6. MFA testing | [06-mfa.md](06-mfa.md) | python-fido2, oathtool, Burp |
| 7. Reporting | [07-reporting.md](07-reporting.md) | Burp export, nuclei/semgrep JSON, your notes |

**Golden rule:** correlate black-box evidence (DAST) with source-level evidence
(SAST) at every stage — the lab deliberately leaves the same bug observable from
both directions (e.g. the SQLi in `/api/products` is visible to semgrep *and* to
sqlmap). Each phase ends by recording findings so nothing is re-derived later.
