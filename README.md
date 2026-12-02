# Security Sandbox / Training Ground

A self-contained, intentionally vulnerable training lab to practice the tooling
listed below. It ships **vulnerable targets only** — a misconfigured **Keycloak**
OIDC/SAML IdP, a vulnerable **Angular** SPA, a vulnerable **Go** REST backend and a
seeded **PostgreSQL** database. The target containers are not Nix-packaged; the
host toolset is provided by the Nix flake in this repository (see
[Tooling environment](#tooling-environment-nix-flake)) and points at the exposed
ports.

> ⚠️ **Do not expose this lab beyond localhost.** Every target contains real
> vulnerabilities on purpose. Run it on an isolated machine/VM or inside a lab
> network only.

## Target map

| Service | Host URL | Purpose / what it trains |
|---|---|---|
| Angular SPA | http://localhost:4200 | Semgrep (JS/TS), source-map-explorer, Burp/mitmproxy, JWT/OIDC flow, XSS, client-side auth bypass |
| Go backend | http://localhost:8080 | sqlmap (SQLi), ffuf/Arjun (param & endpoint fuzzing), nuclei, SSRF, RCE, IDOR, JWT attacks, Autorize |
| Keycloak | http://localhost:8081 (admin console `/admin`, realm `lab`) | OAUTHScan, SAML Raider, JWT Editor, jwt_tool, OIDF Conformance Suite, kcadm, fido2/oathtool (MFA) |
| PostgreSQL | localhost:5432 (`sandbox`/`password`) | sqlmap direct-DB, hashcat (captured hashes), credential reuse |

Default credentials (all intentionally weak):
- Keycloak admin: `admin` / `admin`
- Keycloak demo users: `admin` / `password`, `alice` / `password`, `bob` / `password`, `mfa-user` / `password`
- PostgreSQL: `sandbox` / `password`

## Quick start

```bash
docker login registry.redhat.io  # Red Hat build of Keycloak image
docker compose up -d --build     # or: make up
docker compose ps
```

Wait until all four services report healthy/running, then:

```bash
curl http://localhost:8080/api/config      # backend leaks its own config
curl http://localhost:8081/realms/lab/.well-known/openid-configuration
open http://localhost:4200
```

## Tooling environment (Nix flake)

[`flake.nix`](flake.nix) packages the complete tool table below for
`x86_64-linux` and `aarch64-linux`. The lab itself is still started with Docker
Compose; the flake only provides the tools. Custom upstream artifacts are
hash-pinned, and [`flake.lock`](flake.lock) pins nixpkgs to the revision used for
the build.

### Prerequisites

- Nix with flakes enabled. Both Fedora 44 and Kali work; a multi-user install is
  recommended.
- Docker (or Podman with a Docker-compatible `docker compose`) for the lab and
  the OIDF Conformance Suite.
- Burp Suite installed separately (proprietary; see [Burp Suite](#burp-suite)).

Enable flakes once:

```bash
mkdir -p ~/.config/nix
echo 'experimental-features = nix-command flakes' >> ~/.config/nix/nix.conf
```

### Use

```bash
nix develop                 # shell with every tool on PATH
nix run .#nmap -- -sV localhost
nix run .#schemathesis -- --help
nix profile install .#nmap  # optional: install one tool globally
```

`nix develop` exports `BURP_EXTENSIONS`, `NUCLEI_TEMPLATES_DIR` and
`OIDF_CONFORMANCE_HOME`, and prints those paths. The scenarios assume
`docker compose up -d` is already running. The shell's `python3` is built with
fido2 2.2.1, so scenario 09's WebAuthn scripts can `import fido2` directly;
`python-fido2` runs that same interpreter.

### Request rate

The flake wraps every tool that has a requests-per-second setting so it defaults
to **5 requests per second**, which keeps the localhost targets responsive:

| Tool | Option injected |
|---|---|
| ffuf | `-rate 5` |
| Arjun | `--rate-limit 5` |
| httpx | `-rl 5` |
| katana | `-rl 5` |
| nuclei | `-rl 5` |
| Schemathesis | `--rate-limit 5/s` (only after `run` / `fuzz`) |
| sqlmap | `--delay 0.2` (0.2 s between requests) |
| subfinder | `-rl 5` |

The wrapper keeps the normal command line (for example
`nix run .#nuclei -- -u http://localhost:8080`), prepends the option, and
delegates to the original binary. Passing the tool's own option later still
wins, so `nuclei -rl 100 ...` overrides the default for a single run. Tools
without a requests-per-second setting are unchanged; in particular nmap's
`--max-rate` is expressed in packets per second, so it is not capped. The
default lives in [`nix/lib/rate-limit.nix`](nix/lib/rate-limit.nix).

### Versions

| Area | Tool | Version | Source / note |
|---|---|---|---|
| Proxy | Burp Suite | 2026.11.1 | wrapper around your local install; not redistributed |
| Proxy | mitmproxy | 12.3.1 | nixpkgs |
| Burp ext. | Autorize | 1.9.4 | BApp Store JAR, hash-pinned |
| Burp ext. | JWT Editor | 2.6.2 | BApp Store JAR, hash-pinned |
| Burp ext. | SAML Raider | 2.5.2 | BApp Store JAR, hash-pinned |
| Burp ext. | OAUTHScan | 1.2 | built from `akabe1/OAUTHScan` |
| Burp ext. | Param Miner | 1.59 | BApp Store JAR, hash-pinned |
| Burp ext. | Turbo Intruder | 2.0.1 | BApp Store JAR, hash-pinned |
| Recon | nmap | 7.991 | nixpkgs |
| Recon | subfinder | 2.17.0 | nixpkgs |
| Recon | httpx | 1.12.0 | nixpkgs |
| Recon | katana | 1.8.0 | nixpkgs |
| Recon | testssl.sh | 3.2.5 | nixpkgs |
| Fuzz | ffuf | 2.3.0 | nixpkgs |
| Fuzz | Arjun | 2.2.7-unstable-2025-02-20 | nixpkgs |
| Fuzz | Schemathesis | 4.33.4 | custom (not in nixpkgs) |
| Vuln scan | Nuclei | 3.11.1 | nixpkgs |
| Vuln scan | nuclei-templates | 10.5.2 | nixpkgs |
| Vuln scan | sqlmap | 1.10.11 | nixpkgs |
| SAST | Semgrep | 1.180.0 | nixpkgs |
| SAST | source-map-explorer | 2.5.3 | custom (not in nixpkgs) |
| Keycloak | Keycloak (reference) | 26.6.7 | Red Hat build, matches lab compose |
| Keycloak | kcadm.sh | 26.6.7 | same Red Hat build as Keycloak |
| Cracking | hashcat | 7.1.2 | nixpkgs |
| OIDC | jwt_tool | 2.3.0 | custom (not in nixpkgs) |
| OIDC | OIDF Conformance Suite | 5.3.4 | custom Docker Compose launcher |
| MFA | python-fido2 | 2.2.1 | nixpkgs `python3Packages.fido2` |
| MFA | oathtool | 2.6.15 | nixpkgs |

**Version policy.** nixpkgs is pinned by revision in `flake.nix`/`flake.lock`,
so `nix flake update` does not change any nixpkgs-provided tool. Change the
revision deliberately when you want to upgrade. Only tools missing from nixpkgs
keep custom expressions: `jwt_tool`, Schemathesis (plus its Python
dependencies), source-map-explorer, Burp/extensions, and the OIDF launcher.
Keycloak is a small override to the Red Hat build 26.6.7 so the reference and
`kcadm` match the lab compose image. Burp itself remains user-supplied.

The packaged `jwt_tool` is patched for Python 3.14's stricter `configparser` and
uses absolute store paths for its bundled wordlists. On first use it creates
`~/.jwt_tool/jwtconf.ini` and continues with the requested operation; incomplete
configs left by older failed runs are backed up to `jwtconf.ini.broken` and
rebuilt automatically. Note that jwt_tool 2.3.0 itself exits with status 1 after
inspect/offline operations.

### Burp Suite

Burp is proprietary and is never put in the Nix store. The `burp` wrapper finds
your install via `BURP_JAR`, `BURP_HOME` or `BURP_BIN`, or the usual install
locations:

```bash
export BURP_JAR="$HOME/BurpSuiteProfessional/burpsuite_pro.jar"
burp
```

The six extensions are pinned and exposed as a directory:

```bash
burp-extensions             # prints the JAR directory
# or: echo "$BURP_EXTENSIONS"
```

Load each JAR from Burp's **Extensions → Installed → Add** dialog. Param Miner
and Turbo Intruder require Burp 2025.x or newer (`MinPlatformVersion 27`).
The wrapper uses Java 21; override it with `BURP_JAVA` if your Burp build needs a
different JDK.

### Keycloak reference and kcadm

```bash
keycloak-reference          # Red Hat build 26.6.7 on http://localhost:8082, admin/admin
kcadm config credentials --server http://localhost:8081 --realm master \
  --user admin --password admin
kcadm get users -r lab
```

`keycloak-reference` copies the Red Hat build of Keycloak 26.6.7 distribution
into `$XDG_DATA_HOME/keycloak-reference` on first run so Keycloak can write its
data and config. Set `KEYCLOAK_HTTP_PORT` to change the port. `kcadm` is the
same 26.6.7 build and can point at either the lab (8081) or the reference
(8082). The lab container uses the matching
`registry.redhat.io/rhbk/keycloak-rhel9:26.6.7` image, which requires a Red Hat
registry login (`docker login registry.redhat.io`).

The reference distribution is fetched from the Red Hat Maven repository
(`keycloak-quarkus-dist-26.6.7.redhat-00003.zip`) and hash-pinned in
[`nix/tools/keycloak.nix`](nix/tools/keycloak.nix).

### OIDF Conformance Suite

```bash
oidf-conformance-suite up
# https://localhost.emobix.co.uk:8443
# add: 127.0.0.1 localhost.emobix.co.uk  to /etc/hosts
oidf-conformance-suite logs
oidf-conformance-suite down     # or: reset (also removes the MongoDB volume)
```

The launcher writes compose state to `$XDG_DATA_HOME/oidf-conformance-suite` and
uses the official 5.3.4 server/nginx images pinned by digest plus `mongo:6.0.13`.
It needs Docker Compose v2 (or `docker-compose`). Ports default to 8443/8444;
override with `OIDF_HTTPS_PORT` / `OIDF_MTLS_PORT`. To upgrade the suite, update
the image digests in [`nix/tools/oidc-mfa.nix`](nix/tools/oidc-mfa.nix).

### Nuclei templates and subfinder

The pinned templates are in the store, so do not rely on
`nuclei -update-templates` (it writes to `$HOME`):

```bash
nuclei -t "$NUCLEI_TEMPLATES_DIR" -u http://localhost:8080
nuclei -t "$NUCLEI_TEMPLATES_DIR" -l urls.txt
```

`subfinder` reads API keys from `~/.config/subfinder/provider-config.yaml` as
usual; the binary itself is fully self-contained.

### Reproducibility

```bash
nix flake check --no-build    # evaluate every package and the devShell
nix flake update              # keeps the revision-pinned nixpkgs versions
```

- `flake.lock` pins nixpkgs revision `2786a2a72088ecf32aea5b3ec52099e6a7cff78f`
  (2026-11-21).
- Custom packages pin their upstream sources with SHA-256; nixpkgs itself is
  pinned by `flake.lock`, and the OIDF images are pinned by digest.
- nixpkgs handles the per-architecture build for both supported systems.
- The flake also exports `overlays.default` for use from NixOS/home-manager:
  `nixpkgs.overlays = [ inputs.pentest-toolset.overlays.default ];`.

## What's inside

```
.
├── flake.nix / flake.lock    # reproducible host toolset
├── nix/                      # package expressions and wrappers
├── docker-compose.yml        # orchestration + ports
├── Makefile                  # up/down/build/logs helpers
├── targets/
│   ├── go-backend/           # vulnerable REST API (Go + lib/pq)
│   ├── angular-app/          # vulnerable Angular 17 SPA (exposed source maps)
│   ├── keycloak/             # realm export with intentional misconfigurations
│   └── db/                   # PostgreSQL schema + seed data
├── scenarios/                # one file per tool AREA, every tool has concrete commands
└── methodology/              # adapted pentest approach, phase by phase
```

## Tool coverage

The scenarios in [`scenarios/`](scenarios/) map each of the following tools to a
concrete target, command and expected finding:

**Proxy** Burp Suite, mitmproxy · **Burp extensions** Autorize, JWT Editor, SAML
Raider, OAUTHScan, Param Miner, Turbo Intruder · **Recon** nmap, subfinder, httpx,
katana, testssl.sh · **Fuzz** ffuf, Arjun, Schemathesis · **Vuln scan** nuclei,
nuclei-templates, sqlmap · **SAST** semgrep, source-map-explorer · **Keycloak**
Keycloak (reference), kcadm.sh · **Cracking** hashcat · **OIDC** jwt_tool, OIDF
Conformance Suite · **MFA** python-fido2, oathtool.

See [`scenarios/README.md`](scenarios/README.md) for the index and
[`methodology/README.md`](methodology/README.md) for the end-to-end approach.
