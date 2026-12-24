#!/usr/bin/env bash
# SO-M1~M4：在本地临时 Postgres 上按顺序执行全部迁移 + seed + 权限/财务测试。
# 不连接线上 Supabase。需要本机有 PostgreSQL 15+（initdb / pg_ctl / psql）。
# 用法：scripts/test_supabase_local.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PGBIN="${PGBIN:-$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)}"
PORT="${PGPORT_TEST:-54329}"
DATA="$(mktemp -d)"
RUN_AS=()
if [ "$(id -u)" = "0" ]; then
  chown postgres "$DATA"
  RUN_AS=(runuser -u postgres --)
fi
cleanup() { "${RUN_AS[@]}" "$PGBIN/pg_ctl" -D "$DATA" -m fast stop >/dev/null 2>&1 || true; rm -rf "$DATA"; }
trap cleanup EXIT

"${RUN_AS[@]}" "$PGBIN/initdb" -D "$DATA" -U postgres --auth=trust >/dev/null
"${RUN_AS[@]}" "$PGBIN/pg_ctl" -D "$DATA" -o "-p $PORT -k /tmp -c listen_addresses=''" -l "$DATA/log" -w start >/dev/null

PSQL=(psql -h /tmp -p "$PORT" -U postgres -d postgres -v ON_ERROR_STOP=1 -q -X -t)
"${PSQL[@]}" -f "$ROOT/supabase/tests/supabase_stub.sql"
for f in "$ROOT"/supabase/migrations/*.sql; do
  echo "migrate: $(basename "$f")"
  "${PSQL[@]}" -1 -f "$f"
done
echo "seed: supabase/seed/seed.sql"
"${PSQL[@]}" -1 -f "$ROOT/supabase/seed/seed.sql"
for t in so_m1_test so_m2_test so_m3_test so_m4_test; do
  "${PSQL[@]}" -f "$ROOT/supabase/tests/$t.sql" 2>&1 | sed 's/^psql:[^ ]* NOTICE:  /  /'
done
