# Phase 1 — Reconnaissance

Objective: a complete, low-noise inventory of what is reachable and what it is.

## 1.1 Network & service discovery (nmap)

```bash
nmap -sV -sC -p 4200,8080,8081,5432 localhost -oN "$TMPDIR/lab/nmap.txt"
```

Record: open ports, service/version banners, HTTP titles, and the PostgreSQL
version. Anything unexpected (extra ports, extra headers) is a lead.

## 1.2 Asset & tech fingerprinting (httpx)

```bash
printf 'http://localhost:4200\nhttp://localhost:8080\nhttp://localhost:8081\n' \
  | httpx -title -tech-detect -status-code -server -json -o "$TMPDIR/lab/httpx.json"
```

Record: `server` headers (`nginx`, `lab-go/1.0`, Keycloak/Undertow), status codes,
and technology fingerprints. This sets expectations for the scanner phase.

## 1.3 Crawl the SPA and API (katana)

```bash
katana -u http://localhost:4200 -d 3 -jc -kf all -o "$TMPDIR/lab/katana-spa.txt"
katana -u http://localhost:8080 -d 2 -jc -o "$TMPDIR/lab/katana-api.txt"
```

Flag in the output: JS bundles and `.map` files, `/assets/config.json`, all
`/api/...` calls, and any URL-shaped secrets. These become the mapping phase's
seed list.

## 1.4 Passive DNS (subfinder — external technique)

Local lab has no DNS surface; practice the passive-discovery technique against your
own test domain:

```bash
subfinder -d example.com -silent | httpx -title -tech-detect -status-code
```

The *habit* it teaches — feed discovered assets into httpx/katana — is what you
repeat against the lab's fixed hosts.

## 1.5 TLS posture (testssl.sh — external/optional)

```bash
testssl --protocols --cipher-per-proto https://your-tls-endpoint
```

Record protocol/cipher weaknesses for the hardening report. The lab runs HTTP, so
this is an external/optional exercise.

## Exit criteria

A written inventory: every reachable port, banner, tech, and the first-cut URL
list. Hand the URL list to Phase 2.
