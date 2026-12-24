#!/usr/bin/env bash
set -euo pipefail
curl -sS --max-time 10 -X POST http://127.0.0.1:18080/webhook \
  -H 'content-type: application/json' \
  -H 'x-sogoh-arm: 502' \
  --data '{"event":"invoice.created","id":"evt_1"}' \
  -D "/home/runner/work/sogoh-labs/sogoh-labs/out/arm-502/response.headers.txt" \
  -o "/home/runner/work/sogoh-labs/sogoh-labs/out/arm-502/response.body.txt" \
  -w 'http_code=%{http_code}\ntime_total=%{time_total}\ntime_starttransfer=%{time_starttransfer}\nsize_download=%{size_download}\nremote_ip=%{remote_ip}\nremote_port=%{remote_port}\nlocal_port=%{local_port}\n'
