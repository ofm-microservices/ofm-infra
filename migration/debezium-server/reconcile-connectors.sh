#!/bin/sh
set -eu

rest="${CONNECT_URL:-http://migration-debezium:8083}"
connector_dir="${CONNECTOR_DIR:-/kafka/config/ofm-connectors}"
services="${RECONCILE_SERVICES:-auth user gig order payment review chat file order-saga registration-saga}"
ready_attempts="${RECONCILE_WAIT_ATTEMPTS:-120}"
ready_interval="${RECONCILE_WAIT_INTERVAL:-5}"

properties_json() {
  awk -F= '
    BEGIN { printf "{"; first=1 }
    /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
    {
      key=$1; value=substr($0, index($0,"=")+1)
      gsub(/\\/, "\\\\", key); gsub(/"/, "\\\"", key)
      gsub(/\\/, "\\\\", value); gsub(/"/, "\\\"", value)
      if (!first) printf ","; first=0
      printf "\"%s\":\"%s\"", key, value
    }
    END { print "}" }
  ' "$1"
}

until curl -fsS "$rest/" >/dev/null 2>&1; do sleep 2; done

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT HUP INT TERM

for service in $services; do
  name="cdc-$service"
  register() {
    payload="$(properties_json "$connector_dir/$service.properties")"
    printf '%s' "$payload" > "$tmp_dir/desired.json"
    if curl -fsS "$rest/connectors/$name/config" > "$tmp_dir/current.json" 2>/dev/null; then
      if python3 - "$tmp_dir/current.json" "$tmp_dir/desired.json" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as current_file:
    current = json.load(current_file)
with open(sys.argv[2], encoding="utf-8") as desired_file:
    desired = json.load(desired_file)
sys.exit(0 if current == desired else 1)
PY
      then
        return 0
      fi
    fi
    curl --max-time 120 -fsS -X PUT "$rest/connectors/$name/config" \
      -H 'Content-Type: application/json' --data-binary @"$tmp_dir/desired.json" >/dev/null
  }
  running() {
    status="$(curl -fsS "$rest/connectors/$name/status" 2>/dev/null || true)"
    printf '%s' "$status" | grep -q '"connector".*"state":"RUNNING"' &&
      printf '%s' "$status" | grep -q '"tasks".*"state":"RUNNING"'
  }

  register || true
  ready=0
  attempt=0
  while [ "$attempt" -lt "$ready_attempts" ]; do
    if running; then ready=1; break; fi
    sleep "$ready_interval"
    attempt=$((attempt + 1))
  done
  if [ "$ready" -ne 1 ]; then
    printf 'connector %s did not become RUNNING after %s checks\n' "$name" "$ready_attempts" >&2
    exit 1
  fi
  printf 'reconciled %s\n' "$name"
done

printf '%s\n' 'all PostgreSQL Debezium connectors are RUNNING'

# Keep the one-shot reconciliation container alive so Compose does not restart
# it in a tight loop after a successful boot.
rm -rf "$tmp_dir"
exec tail -f /dev/null
