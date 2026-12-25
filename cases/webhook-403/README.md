# `webhook-403` — three-layer 403 experiment

One POST goes through three layers, and each layer keeps its own record:

```
sender   curl on the runner host (request.sh, one POST /webhook)
  -> gateway   nginx, published on 127.0.0.1:18080, proxy_pass http://upstream:80
     -> upstream   nginx, on the docker network as "upstream", answers 403 or 200
```

Two arms, one field apart:

| Arm | Upstream config | `/webhook` location | Expected |
| --- | --- | --- | --- |
| `403` | `upstream-403.conf` | `deny all;` | upstream itself writes 403; gateway passes it through |
| `200` | `upstream-200.conf` | `return 200 '{"received":true,"layer":"upstream"}'` | upstream answers 200 JSON |

Everything else is identical: same pinned image and digest, same network
(`lab403`), same gateway config (`gateway.conf`), same request, same
log-truncation step. The gateway config never changes between arms.

## Files

| File | Role |
| --- | --- |
| `upstream-403.conf` | upstream site config; `location = /webhook` is `deny all;` |
| `upstream-200.conf` | upstream site config; `location = /webhook` returns 200 JSON |
| `gateway.conf` | gateway site config, proxying to the upstream's port 80 |
| `run-arm.sh` | runs one arm: start upstream with arm config, start gateway, wait for `/healthz`, truncate logs, send one POST, capture, then one direct probe to `127.0.0.1:18081` |

## What one arm captures

- `response.headers.txt` / `response.body.txt` — raw response from the gateway, straight from curl
- `response.metrics.txt` — `http_code`, `time_total`, `time_starttransfer`, sizes, connection
- `gateway-access.log`, `gateway-error.log` — the gateway's own record
- `upstream-access.log`, `upstream-error.log` — the upstream's own record, plus line counts
- `direct-upstream.*` — one extra POST sent straight to the upstream's published port (18081) **after** the logs above were read; bypasses the gateway
- `phases.log` — timestamped phase markers, so a stuck layer is visible in the results

## Re-run

Push a change under `cases/webhook-403/` (the push trigger), or dispatch
**Evidence — webhook 403 (sender → nginx gateway → upstream)** manually. The
pipeline refuses `latest`, insists on the pinned digest, and commits the output
to `results/webhook-403-forbidden/1.30.9/`.
