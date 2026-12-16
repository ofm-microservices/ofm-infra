#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

mkdir -p "$tmp_dir/bin" "$tmp_dir/connectors"
printf 'connector.class=example.Source\ntopics=test\n' > "$tmp_dir/connectors/auth.properties"
cat > "$tmp_dir/bin/curl" <<'CURL'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$CURL_CALL_LOG"
url="${!#}"
case "$url" in
  */connectors/cdc-auth/config)
    printf '{"connector.class":"example.Source","topics":"test"}'
    ;;
  */connectors/cdc-auth/status)
    printf '{"connector":{"state":"RUNNING"},"tasks":[{"state":"RUNNING"}]}'
    ;;
  *) printf '{}' ;;
esac
CURL
chmod +x "$tmp_dir/bin/curl"

CURL_CALL_LOG="$tmp_dir/curl.log" \
CONNECT_URL=http://connect.test \
CONNECTOR_DIR="$tmp_dir/connectors" \
RECONCILE_SERVICES=auth \
PATH="$tmp_dir/bin:$PATH" \
  bash "$repo_dir/reconcile-connectors.sh" > "$tmp_dir/output.log" 2>&1 &
script_pid=$!
for _ in $(seq 1 100); do
  if rg -q 'all PostgreSQL Debezium connectors are RUNNING' "$tmp_dir/output.log" 2>/dev/null; then
    break
  fi
  sleep 0.05
done
kill "$script_pid" 2>/dev/null || true
wait "$script_pid" 2>/dev/null || true

if rg -q -- '(-X DELETE|-X PUT)' "$tmp_dir/curl.log"; then
  echo "reconciliation modified an already-registered connector" >&2
  cat "$tmp_dir/curl.log" >&2
  exit 1
fi
