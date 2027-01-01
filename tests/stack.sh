#!/bin/sh
# بيئة اختبار كاملة: Postgres شغال + PostgREST + خادم التطبيق. المتغيرات: PGHOST PGPORT PGUSER POSTGREST
set -e
H=$(cd "$(dirname "$0")/.." && pwd); W=/tmp/almudammer-stack; mkdir -p $W; for p in $W/*.pid; do [ -f "$p" ] && kill "$(cat "$p")" 2>/dev/null || true; done; sleep 1
"$H/supabase/tests/run_local.sh" almudammer_e2e
printf 'db-uri = "postgres://authenticator:local@localhost:%s/almudammer_e2e"\ndb-schemas = "public"\ndb-anon-role = "anon"\njwt-secret = "local-test-secret-local-test-secret-123"\nserver-port = 3300\ndb-max-rows = 1000\n' "${PGPORT:-5432}" > $W/rest.conf
nohup "${POSTGREST:-postgrest}" $W/rest.conf > $W/rest.log 2>&1 & echo $! > $W/rest.pid
nohup node "$H/tests/server.mjs" "$H" 8130 3300 almudammer_e2e > $W/web.log 2>&1 & echo $! > $W/web.pid
sleep 3; cat $W/web.log
