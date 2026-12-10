#!/usr/bin/env bash
# Runs the pgTAP tests against the local stack (supabase test db cannot mount ~/Desktop under Colima).
set -u
cd "$(dirname "$0")"
DB="${DB_URL:-postgresql://postgres:postgres@127.0.0.1:54322/postgres}"
fail=0
out=$(mktemp)
for f in 00_helpers.sql *.test.sql; do
  [ "$f" = "00_helpers.sql" ] || echo "# $f"
  psql "$DB" -At -v ON_ERROR_STOP=1 -q -c "set client_min_messages=warning" -f "$f" >"$out" 2>&1 || { fail=1; echo "psql failed on $f"; }
  cat "$out"
  grep -Eq '^(not ok|# Looks like)' "$out" && fail=1
done
rm -f "$out"
exit $fail
