# `webhook-504` — where a gateway-timeout 504 is born

One POST goes through two layers, and each layer keeps its own record:

```
sender   curl on the runner host (request.sh, one POST /webhook)
  -> gateway   nginx, published on 127.0.0.1:18080, proxy_pass http://upstream:80
               proxy_read_timeout 2s; proxy_next_upstream off
     -> upstream   on the docker network as "upstream", port 80
```

Two arms, one upstream apart:

| Arm | Upstream | Expected |
| --- | --- | --- |
| `504` | `busybox` `nc -l -p 80` with stdin held open by `sleep 60`: accepts the TCP connection, reads the request, writes nothing back | gateway hits `proxy_read_timeout` and answers 504 |
| `200` | nginx (same pinned image as the gateway), `upstream-200.conf` answers 200 JSON | gateway passes the 200 through |

The gateway config is identical in both arms, including `proxy_read_timeout 2s`.
`2s` (not nginx's 60 s default) is the only change from a production default, so
the arm finishes in seconds; the mechanism — the gateway stops waiting for the
upstream's response headers — is the same one a 60 s or 110 s timeout produces.

`proxy_next_upstream off;` is set on purpose: this case measures the timeout
itself, not how many times a client or proxy retries it.

## Files

| File | Role |
| --- | --- |
| `logformat.conf` | `log_format sogoh_timing …;` — mounted as `/etc/nginx/conf.d/00-sogoh-logformat.conf` so it sits in the `http` context (nginx rejects `log_format` inside a `server` block) |
| `gateway.conf` | gateway site config, identical in both arms; `proxy_read_timeout 2s`, writes the `sogoh_timing` access log with `rt=` / `urt=` / `us=` |
| `upstream-200.conf` | control upstream: nginx answers 200 JSON on `/webhook` |
| `run-arm.sh` | runs one arm: start upstream (kind `hang` or `nginx`), start gateway, wait for readiness, truncate logs, send one POST, capture; mounts `logformat.conf` into both nginx containers |

## What one arm captures

- `response.headers.txt` / `response.body.txt` — raw response, straight from curl
- `response.metrics.txt` — `http_code`, `time_total`, `time_starttransfer`, sizes, connection
- `gateway-access.log`, `gateway-error.log` — the gateway's own record (504 + `upstream timed out`)
- `upstream-access.log`, `upstream-error.log` — for the `200` arm
- `upstream-received.txt`, `upstream-received-bytes.txt` — for the `504` arm: what the silent upstream actually got
- `upstream-proc-net.txt` — for the `504` arm: `/proc/net/tcp` and `/proc/net/tcp6` at readiness time, so the listening address is on record (busybox `nc` tries IPv6 first)
- `phases.log` — timestamped phase markers, plus `upstream-container-log.txt` and the ready line
  for the silent listener (where no access log exists)

## Re-run

Push a change under `cases/webhook-504/` (the push trigger), or dispatch
**Evidence — webhook 504 (sender → nginx gateway → upstream)** manually. The
pipeline refuses `latest` for either image, pins the nginx digest, records the
busybox digest it pulled, and commits the output to
`results/webhook-504-timeout/1.30.9/`.
