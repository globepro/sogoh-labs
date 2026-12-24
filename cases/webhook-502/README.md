# `webhook-502` — three-layer gateway experiment

One POST goes through three layers, and each layer keeps its own record:

```
sender   curl on the runner host (request.sh, one POST /webhook)
  -> gateway   nginx, published on 127.0.0.1:18080, proxy_pass http://upstream:<port>
     -> upstream   nginx, on the docker network as "upstream", answers 200 on /webhook
```

Two arms, one field apart:

| Arm | Gateway config | `proxy_pass` | Expected |
| --- | --- | --- | --- |
| `502` | `gateway-502.conf` | `http://upstream:9999` (nothing listens) | gateway answers 502 |
| `200` | `gateway-200.conf` | `http://upstream:80` (upstream listens) | upstream answers 200 |

Everything else is identical: same pinned image and digest, same network, same
upstream config, same request, same log-truncation step.

## Files

| File | Role |
| --- | --- |
| `upstream.conf` | upstream site config; `location = /webhook` returns 200 JSON |
| `gateway-502.conf` | gateway site config, proxying to the closed port 9999 |
| `gateway-200.conf` | gateway site config, proxying to the open port 80 |
| `run-arm.sh` | runs one arm: swap gateway config, wait for `/healthz`, truncate logs, send one POST, capture |

## What one arm captures

- `response.headers.txt` / `response.body.txt` — raw response, straight from curl
- `response.metrics.txt` — `http_code`, `time_total`, `time_starttransfer`, sizes, connection
- `gateway-access.log`, `gateway-error.log` — the gateway's own record
- `upstream-access.log`, `upstream-error.log` — the upstream's own record, plus line counts
- `phases.log` — timestamped phase markers, so a stuck layer is visible in the results

## Re-run

Push a change under `cases/webhook-502/` (the push trigger), or dispatch
**Evidence — webhook 502 (sender → nginx gateway → upstream)** manually. The
pipeline refuses `latest`, insists on the pinned digest, and commits the output
to `results/webhook-502-bad-gateway/1.30.9/`.
