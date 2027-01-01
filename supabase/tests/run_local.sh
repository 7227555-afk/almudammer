#!/bin/sh
# يشغل Postgres مؤقت ويختبر الجداول والصلاحيات. يحتاج PostgreSQL 15 أو أحدث
set -e
H=$(cd "$(dirname "$0")/.." && pwd); DB=${1:-almudammer_test}
psql -q -v ON_ERROR_STOP=1 -d postgres -c "drop database if exists $DB" -c "create database $DB"
psql -q -v ON_ERROR_STOP=1 -d $DB -f "$H/tests/local_supabase_stub.sql"
for f in "$H"/migrations/*.sql; do psql -q -v ON_ERROR_STOP=1 -1 -d $DB -f "$f"; done
psql -q -v ON_ERROR_STOP=1 -d $DB -x -t -f "$H/tests/permissions.sql"
psql -q -v ON_ERROR_STOP=1 -d $DB -x -t -f "$H/tests/permissions_modules.sql"
psql -q -v ON_ERROR_STOP=1 -d $DB -x -t -f "$H/tests/audit_findings.sql"
psql -q -v ON_ERROR_STOP=1 -d $DB -x -t -f "$H/tests/chat.sql"
