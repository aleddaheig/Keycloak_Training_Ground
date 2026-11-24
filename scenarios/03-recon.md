# 03 — Recon (nmap, subfinder, httpx, katana, testssl.sh)

Goal: enumerate what is listening, identify tech, and crawl the exposed surface
before any intrusive testing.

## nmap (7.993)

The lab listens on localhost. Enumerate the four services:

```bash
nmap -sV -sC -p 4200,8080,8081,5432 localhost
nmap -sV -p 8080 --script http-enum,http-headers,http-title localhost
nmap -sV -p 5432 --script pgsql-brute localhost   # optional, careful
```

Expected: service banners (nginx, Go HTTP, Keycloak/Undertow, PostgreSQL), HTTP
titles, and — with `http-enum` — interesting paths like `/debug/pprof/`.

> All nmap scripts and service probes stay local; do not scan machines you don't own.

## subfinder (v2.17.0)

subfinder is passive DNS/asset discovery — it needs real domains, so the local lab
doesn't exercise it. Use it to practice the *technique* against your own test
domain, then bring the technique back to the lab's HTTP layer with httpx/katana:

```bash
subfinder -d example.com -silent | httpx -title -tech-detect -status-code
```

Config: `~/.config/subfinder/provider-config.yaml` for API keys. `-silent -o hosts.txt`
writes a host list for the next stage.

Expected: a repeatable asset-discovery → liveness pipeline; in the lab it's
replaced by the fixed `localhost` port map.

## httpx (v1.12.0)

httpx turns hosts/URLs into a probeable list with banners/tech:

```bash
printf 'http://localhost:4200\nhttp://localhost:8080\nhttp://localhost:8081\nhttp://localhost:5432\n' \
  | httpx -title -tech-detect -status-code -server -content-length -follow-redirects
```

Expected: HTTP status, `server` header (nginx, `lab-go/1.0`, Keycloak), and
technology fingerprints. `-json` gives structured output for later automation.

## katana (v1.8.0)

katana crawls the SPA and its JS to find endpoints, secrets-shaped strings, and files:

```bash
katana -u http://localhost:4200 -d 3 -jc -kf all -o urls.txt
katana -u http://localhost:8080 -d 2 -jc -o api-urls.txt
```

Look in the output for:

- `/assets/config.json` (runtime config shipped to the browser)
- `main.*.js` and `main.*.js.map` (exposed source maps)
- `/api/...` endpoints the SPA calls
- hardcoded URLs like `postgres://sandbox:password@db:5432/sandbox`

Expected: full JS-driven surface map including the source-map and config leaks.

## testssl.sh (v3.2.5)

testssl.sh audits TLS. The lab runs plain HTTP by default, so point it at a TLS
endpoint you're allowed to test (or enable TLS on Keycloak first):

```bash
testssl https://localhost:8443
testssl --protocols --cipher-per-proto --hints https://example.com
```

Expected: protocol/cipher weaknesses (TLS1.0/1.1, weak ciphers, missing HSTS), which
you can later map to a hardening report. This tool is *external-facing* — keep it
legal.
