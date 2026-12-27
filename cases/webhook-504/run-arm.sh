#!/usr/bin/env bash
# One arm of the webhook 504 experiment.
#
#   sender (this script's request.sh, curl on the runner host)
#     -> gateway (nginx container, published on 127.0.0.1:18080)
#        -> upstream (on the docker network as "upstream", port 80)
#
# Arm 504 ("hang"): the upstream accepts the TCP connection and never writes a
# response (busybox nc with its stdin held open by sleep). The gateway reads no
# response header, hits proxy_read_timeout 2s and answers 504.
# Arm 200 ("nginx"): the upstream is the same pinned nginx image as the gateway
# and answers 200 JSON immediately.
#
# Both arms use the same gateway.conf, network (lab504) and one POST; only the
# upstream differs. Everything a layer wrote is captured as-is: no trimming,
# no rewriting.
set -uo pipefail

ARM="$1"           # 504 | 200
KIND="$2"          # hang | nginx
OUT="${3:-out}"
NGINX_IMAGE="${NGINX_IMAGE:?NGINX_IMAGE must be set (nginx@sha256:...)}"
BUSYBOX_IMAGE="${BUSYBOX_IMAGE:-}"

DEST="$OUT/arm-${ARM}"
mkdir -p "$DEST"

say() {
  echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] arm ${ARM}: $*"
  echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] arm ${ARM}: $*" >> "$DEST/phases.log"
}

: > "$DEST/phases.log"
say "start upstream_kind=${KIND} gateway_conf=cases/webhook-504/gateway.conf image=${NGINX_IMAGE} busybox=${BUSYBOX_IMAGE:-none}"

# --- upstream: this arm's server ---------------------------------------------
timeout -k 5 30 docker rm -f gateway upstream >/dev/null 2>&1 || true

if [ "$KIND" = "hang" ]; then
  if [ -z "$BUSYBOX_IMAGE" ]; then
    say "BUSYBOX_IMAGE is empty; cannot start the non-responding upstream"
    exit 0
  fi
  # One listener, one connection. `sleep 60` keeps stdin open and silent, so nc
  # writes zero bytes back and never closes; the request bytes it does receive
  # land in /tmp/capture/received.txt.
  #
  # Busybox nc opens an AF_INET6 socket first and only falls back to IPv4 when
  # IPv6 is unavailable (networking/nc_bloaty.c: "We try IPv6, then IPv4"), so a
  # plain `nc -l -p 80` may sit in /proc/net/tcp6 as :: port 0050. Bind 0.0.0.0
  # explicitly with -s when the build has it, and fall back to the plain form if
  # -s is rejected; readiness below accepts either address family.
  if ! timeout -k 5 90 docker run -d --name upstream --network lab504 \
    "$BUSYBOX_IMAGE" sh -c 'mkdir -p /tmp/capture; sleep 60 | nc -l -p 80 -s 0.0.0.0 > /tmp/capture/received.txt 2>/tmp/capture/nc.err || { sleep 60 | nc -l -p 80 > /tmp/capture/received.txt; }' \
    > "$DEST/upstream-container-id.txt" 2> "$DEST/upstream-run.err"; then
    say "upstream container start FAILED (see upstream-run.err)"
    cat "$DEST/upstream-run.err" >&2
    exit 0
  fi
  say "upstream container $(cat "$DEST/upstream-container-id.txt") (busybox nc, accepts and stays silent)"

  ucode=""
  utries=0
  for i in $(seq 1 40); do
    utries=$i
    if timeout 6 docker exec upstream sh -c "grep -qi ':0050 ' /proc/net/tcp || grep -qi ':0050 ' /proc/net/tcp6" 2>/dev/null; then
      ucode="listening"
      break
    fi
    sleep 0.5
  done
  timeout 20 docker exec upstream sh -c 'cat /proc/net/tcp /proc/net/tcp6' > "$DEST/upstream-proc-net.txt" 2>&1 || true
  say "upstream listener=$ucode after ${utries} tries"
  if [ "$ucode" != "listening" ]; then
    timeout 20 docker logs upstream > "$DEST/upstream-startup.log" 2>&1 || true
    timeout 20 docker exec upstream sh -c 'cat /tmp/capture/nc.err 2>/dev/null' > "$DEST/upstream-nc.err" 2>&1 || true
    say "upstream never started listening; aborting arm"
    exit 0
  fi
else
  if ! timeout -k 5 90 docker run -d --name upstream --network lab504 \
    -v "$PWD/cases/webhook-504/logformat.conf:/etc/nginx/conf.d/00-sogoh-logformat.conf:ro" \
    -v "$PWD/cases/webhook-504/upstream-200.conf:/etc/nginx/conf.d/default.conf:ro" \
    -p 18081:80 \
    "$NGINX_IMAGE" > "$DEST/upstream-container-id.txt" 2> "$DEST/upstream-run.err"; then
    say "upstream container start FAILED (see upstream-run.err)"
    cat "$DEST/upstream-run.err" >&2
    exit 0
  fi
  say "upstream container $(cat "$DEST/upstream-container-id.txt") (nginx 200 JSON)"

  ucode=""
  utries=0
  for i in $(seq 1 40); do
    utries=$i
    ucode=$(timeout 6 curl -s --max-time 2 -o /dev/null -w '%{http_code}' http://127.0.0.1:18081/healthz 2>/dev/null || true)
    if [ "$ucode" = "200" ]; then break; fi
    sleep 0.5
  done
  say "upstream healthz=$ucode after ${utries} tries"
  if [ "$ucode" != "200" ]; then
    timeout 20 docker logs upstream > "$DEST/upstream-startup.log" 2>&1 || true
    say "upstream never became ready; aborting arm"
    exit 0
  fi
fi

# --- gateway: same config in both arms --------------------------------------
if ! timeout -k 5 90 docker run -d --name gateway --network lab504 \
  -v "$PWD/cases/webhook-504/logformat.conf:/etc/nginx/conf.d/00-sogoh-logformat.conf:ro" \
  -v "$PWD/cases/webhook-504/gateway.conf:/etc/nginx/conf.d/default.conf:ro" \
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
say "gateway healthz=$code after ${tries} tries"
if [ "$code" != "200" ]; then
  timeout 20 docker logs gateway > "$DEST/gateway-startup.log" 2>&1 || true
  say "gateway never became ready; aborting arm"
  exit 0
fi

# --- logs: one request per arm ----------------------------------------------
timeout 20 docker exec gateway sh -c ': > /var/log/nginx/sogoh-access.log; : > /var/log/nginx/sogoh-error.log' || say "gateway log truncate failed"
if [ "$KIND" = "nginx" ]; then
  timeout 20 docker exec upstream sh -c ': > /var/log/nginx/sogoh-access.log; : > /var/log/nginx/sogoh-error.log' || say "upstream log truncate failed"
  say "logs truncated on gateway and upstream"
else
  say "logs truncated on gateway (upstream is a silent listener, nothing to truncate)"
fi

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
  echo "upstream_kind=${KIND}"
  echo "gateway_conf=cases/webhook-504/gateway.conf"
  echo "upstream_conf=cases/webhook-504/upstream-200.conf"
  echo "nginx_image=${NGINX_IMAGE}"
  echo "busybox_image=${BUSYBOX_IMAGE:-none}"
} > "$DEST/timestamps.txt"

say "sending POST /webhook"
timeout -k 5 20 "$DEST/request.sh" > "$DEST/response.metrics.txt" 2> "$DEST/response.curlerr.txt"
CURL_RC=$?
echo "curl_exit_code=$CURL_RC" >> "$DEST/response.curlerr.txt"
echo "ended_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$DEST/timestamps.txt"
say "request done curl_exit=${CURL_RC} $(tr '\n' ' ' < "$DEST/response.metrics.txt" 2>/dev/null || true)"

# --- logs of each layer -----------------------------------------------------
timeout 20 docker exec gateway cat /var/log/nginx/sogoh-access.log > "$DEST/gateway-access.log" || say "gateway access.log capture failed"
timeout 20 docker exec gateway cat /var/log/nginx/sogoh-error.log  > "$DEST/gateway-error.log"  || say "gateway error.log capture failed"
timeout 20 docker exec gateway sh -c 'wc -l < /var/log/nginx/sogoh-access.log' > "$DEST/gateway-access-lines.txt" || true
timeout 20 docker exec gateway sh -c 'wc -l < /var/log/nginx/sogoh-error.log'  > "$DEST/gateway-error-lines.txt"  || true

if [ "$KIND" = "nginx" ]; then
  timeout 20 docker exec upstream cat /var/log/nginx/sogoh-access.log > "$DEST/upstream-access.log" || say "upstream access.log capture failed"
  timeout 20 docker exec upstream cat /var/log/nginx/sogoh-error.log  > "$DEST/upstream-error.log"  || say "upstream error.log capture failed"
  timeout 20 docker exec upstream sh -c 'wc -l < /var/log/nginx/sogoh-access.log' > "$DEST/upstream-access-lines.txt" || true
  timeout 20 docker exec upstream sh -c 'wc -l < /var/log/nginx/sogoh-error.log'  > "$DEST/upstream-error-lines.txt"  || true
else
  # What the silent upstream actually received, verbatim, and how many bytes.
  sleep 1
  timeout 20 docker exec upstream sh -c 'cat /tmp/capture/received.txt' > "$DEST/upstream-received.txt" 2> "$DEST/upstream-received.err" || say "upstream received capture failed"
  timeout 20 docker exec upstream sh -c 'wc -c < /tmp/capture/received.txt' > "$DEST/upstream-received-bytes.txt" || true
  timeout 20 docker logs upstream > "$DEST/upstream-container-log.txt" 2>&1 || true
fi

# --- what answered, in its own words ---------------------------------------
timeout 20 docker exec gateway nginx -v > "$DEST/gateway-nginx-version.txt" 2>&1 || true
if [ "$KIND" = "nginx" ]; then
  timeout 20 docker exec upstream nginx -v > "$DEST/upstream-nginx-version.txt" 2>&1 || true
else
  timeout 20 docker exec upstream busybox > "$DEST/upstream-busybox-version.txt" 2>&1 || true
fi

say "arm ${ARM} finished"
