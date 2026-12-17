#!/usr/bin/env bash
# The releases of the walkthrough, section 5, side by side: how many transactions do they get through, how many deadlocks?
#
#     ./poly db up postgres
#     tracks/incidents/02-wrong-counters/rollout/measure.sh [seconds per pair, default 12]
#
# Three people like and unlike one post in 8 connections; half of the transactions run the code of one release, half of the
# other. It spoils the walkthrough. It works in a unique database and removes it at the end.
set -euo pipefail

seconds=${1:-12}
container=$(docker ps --filter label=com.docker.compose.project=testsaregreen --filter label=com.docker.compose.service=postgres --format '{{.Names}}')
[ -n "$container" ] || { echo "PostgreSQL is not running: ./poly db up postgres" >&2; exit 1; }

sql() { docker exec -i "$container" psql -U polygon -d "$1" -v ON_ERROR_STOP=1 -qAt; }
workspace=$(docker exec "$container" mktemp -d /tmp/rollout.XXXXXXXXXX)
[[ "$workspace" =~ ^/tmp/rollout\.[a-zA-Z0-9]{10}$ ]] || exit 1
database=rollout_${workspace##*.}
created=false
cleanup() {
  docker exec "$container" rm -rf -- "$workspace" || echo "Could not remove $workspace" >&2
  if "$created"; then
    echo "DROP DATABASE \"$database\" WITH (FORCE)" | sql postgres
  fi
}
trap cleanup EXIT
echo "CREATE DATABASE \"$database\"" | sql postgres
created=true

# What a release does before it inserts or deletes the like. All of them then change the counter only if a row was written.
lock_post="SELECT id FROM posts WHERE id = 1 FOR NO KEY UPDATE;"
lock_tap="SELECT pg_advisory_xact_lock(hashtextextended('like:1:' || :person, 0));"
release() {   # name, the locks it takes first
  docker exec -i "$container" sh -c "cat > $workspace/$1-like" <<SQL
\\set person random(1, 3)
BEGIN;
$2
WITH done AS (INSERT INTO likes (post_id, user_id) VALUES (1, :person) ON CONFLICT (post_id, user_id) DO NOTHING RETURNING 1)
SELECT count(*) AS written FROM done \\gset
\\if :written
UPDATE posts SET like_count = like_count + 1 WHERE id = 1;
\\endif
COMMIT;
SQL
  docker exec -i "$container" sh -c "cat > $workspace/$1-unlike" <<SQL
\\set person random(1, 3)
BEGIN;
$2
WITH done AS (DELETE FROM likes WHERE post_id = 1 AND user_id = :person RETURNING 1)
SELECT count(*) AS written FROM done \\gset
\\if :written
UPDATE posts SET like_count = like_count - 1 WHERE id = 1;
\\endif
COMMIT;
SQL
}
release B "$lock_post"
release C1 "$lock_tap $lock_post"
release C2 "$lock_tap"
release D ""

together() {   # two releases
  sql "$database" <<'SQL' 2>/dev/null
DROP TABLE IF EXISTS likes, posts;
CREATE TABLE posts (id int PRIMARY KEY, like_count int NOT NULL DEFAULT 0);
CREATE TABLE likes (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, post_id int NOT NULL REFERENCES posts, user_id int NOT NULL,
                    UNIQUE (post_id, user_id));
INSERT INTO posts VALUES (1);
SQL
  before=$(deadlocks)
  processed=$(docker exec "$container" pgbench -n -U polygon -d "$database" -c 8 -j 1 -T "$seconds" --max-tries=20 \
      -f "$workspace/$1-like" -f "$workspace/$1-unlike" -f "$workspace/$2-like" -f "$workspace/$2-unlike" 2>/dev/null \
    | sed -n 's/^number of transactions actually processed: //p')
  sleep 1                            # the statistics arrive a little later
  right=$(echo "SELECT CASE WHEN like_count = (SELECT count(*) FROM likes) THEN 'right' ELSE 'WRONG' END FROM posts" | sql "$database")
  printf '%-10s %12s %10s   %s\n' "$1 + $2" "$processed" "$(($(deadlocks) - before))" "$right"
}
deadlocks() { echo "SELECT deadlocks FROM pg_stat_database WHERE datname = '$database'" | sql postgres; }

printf '%-10s %12s %10s   %s\n' releases transactions deadlocks counter
for pair in "B B" "B D" "B C1" "C1 C2" "C2 D" "D D"; do together "${pair% *}" "${pair#* }"; done
