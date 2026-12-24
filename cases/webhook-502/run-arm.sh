#!/usr/bin/env bash
# One arm of the webhook 502 experiment.
#
#   sender (this script, curl on the runner host)
#     -> gateway (nginx container, published on 127.0.0.1:18080)
#        -> upstream (nginx container, on the docker network as "upstream")
#
# Steps: swap the gateway config for this arm, wait for /healthz, truncate the
# logs of all three layers so this arm holds exactly one request, send one POST
# /webhook, then capture status line, headers, body, timing and the logs of each
# layer. Nothing is trimmed or rewritten afterwards.
set -euo pipefail

ARM="$1"    # 502 | 200
CONF="$2"   # gateway-502.conf | gateway-200.conf
OUT="${3:-out}"
NGINX_IMAGE="${NGINX_IMAGE:?NGINX_IMAGE must be set (NGINX_IMAGE=nginx@sha256:...)}"

DEST="$OUT/arm-${ARM}"
mkdir -p "$DEST"

# --- gateway: this arm's config ---------------------------------------------
docker rm -f gateway >/dev/null 2>&1 || true
docker run -d --name gateway --network lab502 \
  -v "$PWD/cases/webhook-502/${CONF}:/etc/nginx/conf.d/default.conf:ro" \
  -p 18080:80 \
  "$NGINX_IMAGE" > "$DEST/gateway-container-id.txt"

code=""
for _ in $(seq 1 30); do
  code=$(curl -s --max-time 2 -o /dev/null -w '%{http_code}' http://127.0.0.1:18080/healthz || true)
  [ "$code" = "200" ] && break
  sleep 1
done
if [ "$code" != "200" ]; then
  echo "gateway not ready (healthz=$code)" >&2
  docker logs gateway >&2
  exit 1
fi

# --- logs: one request per arm ----------------------------------------------
docker exec gateway  sh -c ': > /var/log/nginx/access.log; : > /var/log/nginx/error.log'
docker exec upstream sh -c ': > /var/log/nginx/access.log; : > /var/log/nginx/error.log'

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

# One request only. The status line, headers, body and timing below come from
# this single invocation.
set +e
"$DEST/request.sh" > "$DEST/response.metrics.txt" 2> "$DEST/response.curlerr.txt"
CURL_RC=$?
set -e
echo "curl_exit_code=$CURL_RC" >> "$DEST/response.curlerr.txt"
if [ "$CURL_RC" != "0" ]; then
  echo "curl failed (exit $CURL_RC)" >&2
  cat "$DEST/response.curlerr.txt" >&2
  exit 1
fi

echo "ended_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$DEST/timestamps.txt"

# --- logs of each layer -----------------------------------------------------
docker exec gateway  cat /var/log/nginx/access.log > "$DEST/gateway-access.log"
docker exec gateway  cat /var/log/nginx/error.log  > "$DEST/gateway-error.log"
docker exec upstream cat /var/log/nginx/access.log > "$DEST/upstream-access.log"
docker exec upstream cat /var/log/nginx/error.log  > "$DEST/upstream-error.log"
docker exec gateway  sh -c 'wc -l < /var/log/nginx/access.log' > "$DEST/gateway-access-lines.txt"
docker exec upstream sh -c 'wc -l < /var/log/nginx/access.log' > "$DEST/upstream-access-lines.txt"
docker exec upstream sh -c 'wc -l < /var/log/nginx/error.log'  > "$DEST/upstream-error-lines.txt"

# --- what answered, in its own words ---------------------------------------
docker exec gateway  nginx -v > "$DEST/gateway-nginx-version.txt" 2>&1 || true
docker exec upstream nginx -v > "$DEST/upstream-nginx-version.txt" 2>&1 || true

echo "arm ${ARM}: $(tr '\n' ' ' < "$DEST/response.metrics.txt")"
