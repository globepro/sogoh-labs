#!/usr/bin/env bash
# One arm of the webhook 502 experiment.
#
#   sender (this script's request.sh, curl on the runner host)
#     -> gateway (nginx container, published on 127.0.0.1:18080)
#        -> upstream (nginx container, on the docker network as "upstream")
#
# Steps: swap the gateway config for this arm, wait for /healthz, truncate the
# logs of the gateway and the upstream so this arm holds exactly one request,
# send one POST /webhook, then capture status line, headers, body, timing and
# the logs of each layer. Nothing is trimmed or rewritten afterwards.
#
# Every docker/curl call is wrapped in `timeout` and every phase appends a line
# to phases.log, so a stuck layer shows up in the committed results instead of
# hanging the job. The script is non-fatal: a failed phase is recorded and the
# remaining captures still run.
set -uo pipefail

ARM="$1"    # 502 | 200
CONF="$2"   # gateway-502.conf | gateway-200.conf
OUT="${3:-out}"
NGINX_IMAGE="${NGINX_IMAGE:?NGINX_IMAGE must be set (NGINX_IMAGE=nginx@sha256:...)}"

DEST="$OUT/arm-${ARM}"
mkdir -p "$DEST"

say() {
  echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] arm ${ARM}: $*"
  echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] arm ${ARM}: $*" >> "$DEST/phases.log"
}

: > "$DEST/phases.log"
say "start conf=cases/webhook-502/${CONF} image=${NGINX_IMAGE}"

# --- gateway: this arm's config ---------------------------------------------
timeout -k 5 30 docker rm -f gateway >/dev/null 2>&1 || true
if ! timeout -k 5 90 docker run -d --name gateway --network lab502 \
  -v "$PWD/cases/webhook-502/${CONF}:/etc/nginx/conf.d/default.conf:ro" \
  -p 18080:80 \
  "$NGINX_IMAGE" > "$DEST/gateway-container-id.txt" 2> "$DEST/gateway-run.err"; then
  say "gateway container start FAILED (see gateway-run.err)"
  cat "$DEST/gateway-run.err" >&2
  exit 0
fi
say "gateway container $(cat "$DEST/gateway-container-id.txt")"

code=""
tries=0
for i in $(seq 1 40); do
  tries=$i
  code=$(timeout 6 curl -s --max-time 2 -o /dev/null -w '%{http_code}' http://127.0.0.1:18080/healthz 2>/dev/null || true)
  if [ "$code" = "200" ]; then break; fi
  sleep 0.5
done
say "healthz=$code after ${tries} tries"
if [ "$code" != "200" ]; then
  timeout 20 docker logs gateway > "$DEST/gateway-startup.log" 2>&1 || true
  say "gateway never became ready; aborting arm"
  exit 0
fi

# --- logs: one request per arm ----------------------------------------------
timeout 20 docker exec gateway  sh -c ': > /var/log/nginx/access.log; : > /var/log/nginx/error.log' || say "gateway log truncate failed"
timeout 20 docker exec upstream sh -c ': > /var/log/nginx/access.log; : > /var/log/nginx/error.log' || say "upstream log truncate failed"
say "logs truncated on gateway and upstream"

# --- sender: the one request ------------------------------------------------
cat > "$DEST/request.sh" <<EOF
#!/usr/bin/env bash
set -euo pipefail
curl -sS --max-time 10 -X POST http://127.0.0.1:18080/webhook \\
  -H 'content-type: application/json' \\
  -H 'x-sogoh-arm: ${ARM}' \\
  --data '{"event":"invoice.created","id":"evt_1"}' \\
  -D "$PWD/$DEST/response.headers.txt" \\
  -o "$PWD/$DEST/response.body.txt" \\
  -w 'http_code=%{http_code}\ntime_total=%{time_total}\ntime_starttransfer=%{time_starttransfer}\nsize_download=%{size_download}\nremote_ip=%{remote_ip}\nremote_port=%{remote_port}\nlocal_port=%{local_port}\n'
EOF
chmod +x "$DEST/request.sh"

{
  echo "started_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "arm=${ARM}"
  echo "gateway_conf=cases/webhook-502/${CONF}"
  echo "nginx_image=${NGINX_IMAGE}"
} > "$DEST/timestamps.txt"

say "sending POST /webhook"
timeout -k 5 20 "$DEST/request.sh" > "$DEST/response.metrics.txt" 2> "$DEST/response.curlerr.txt"
CURL_RC=$?
echo "curl_exit_code=$CURL_RC" >> "$DEST/response.curlerr.txt"
echo "ended_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$DEST/timestamps.txt"
say "request done curl_exit=${CURL_RC} $(tr '\n' ' ' < "$DEST/response.metrics.txt" 2>/dev/null || true)"

# --- logs of each layer -----------------------------------------------------
timeout 20 docker exec gateway  cat /var/log/nginx/access.log > "$DEST/gateway-access.log"  || say "gateway access.log capture failed"
timeout 20 docker exec gateway  cat /var/log/nginx/error.log  > "$DEST/gateway-error.log"   || say "gateway error.log capture failed"
timeout 20 docker exec upstream cat /var/log/nginx/access.log > "$DEST/upstream-access.log" || say "upstream access.log capture failed"
timeout 20 docker exec upstream cat /var/log/nginx/error.log  > "$DEST/upstream-error.log"  || say "upstream error.log capture failed"
timeout 20 docker exec gateway  sh -c 'wc -l < /var/log/nginx/access.log' > "$DEST/gateway-access-lines.txt"  || true
timeout 20 docker exec upstream sh -c 'wc -l < /var/log/nginx/access.log' > "$DEST/upstream-access-lines.txt" || true
timeout 20 docker exec upstream sh -c 'wc -l < /var/log/nginx/error.log'  > "$DEST/upstream-error-lines.txt"  || true

# --- what answered, in its own words ---------------------------------------
timeout 20 docker exec gateway  nginx -v > "$DEST/gateway-nginx-version.txt" 2>&1 || true
timeout 20 docker exec upstream nginx -v > "$DEST/upstream-nginx-version.txt" 2>&1 || true

say "arm ${ARM} finished"
