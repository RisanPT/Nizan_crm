#!/usr/bin/env bash
# A throwaway local backend for screenshots: test data only, one login per role, no live data, no outside calls.
#
#   tool/shots_backend.sh start     start a local MongoDB on 127.0.0.1:27099 and a copy of the backend on :5099,
#                                   seed test users + sample data (first time), save one login per role in .ux/.auth/
#   tool/shots_backend.sh reseed    wipe the test database and seed it again (then logins again)
#   tool/shots_backend.sh stop      stop the backend copy and the test MongoDB (only the ones this script started)
#
# Then:  SHOTS_ENV_FILE=.ux/shots.env tool/shots.sh <folder> all
#
# Safety:
#   - The backend is COPIED into .ux/.backend without any .env file; it gets its own .env pointing at
#     mongodb://127.0.0.1:27099/nizan_shots. The seed refuses any other database.
#   - tool/shots_backend/guard.mjs is loaded first and refuses every connection that is not to this machine
#     (live database, Dropbox, Meta, Timebox, mail, Cloudinary…).
#   - Test passwords are generated here and kept in .ux/.auth/test-users.json (git-ignored, never printed).
# Needs: mongod (brew mongodb-community), Node 18+, the backend repo next to this one (or SHOTS_BACKEND_DIR).
set -eo pipefail
cd "$(dirname "$0")/.."
ROOT=$(pwd)
SRC="${SHOTS_BACKEND_DIR:-$ROOT/../backend}"
UX="$ROOT/.ux"
DB_DIR="$UX/.mongo"
BE="$UX/.backend"
DB_PORT=27099
API_PORT=5099

die() { echo "✖ $*" >&2; exit 1; }
api_up() { curl -s -o /dev/null -w '%{http_code}' "http://localhost:$API_PORT/api/auth/me" 2>/dev/null | grep -q 401; }

start_mongo() {
  if lsof -nP -iTCP:$DB_PORT -sTCP:LISTEN >/dev/null 2>&1; then
    [ -f "$DB_DIR/mongod.pid" ] || die "Something else is using port $DB_PORT. Stop it or free the port."
    echo "• Test MongoDB already running (127.0.0.1:$DB_PORT)"
    return
  fi
  command -v mongod >/dev/null || die "mongod not found (brew install mongodb-community)."
  mkdir -p "$DB_DIR/data"
  mongod --port $DB_PORT --bind_ip 127.0.0.1 --dbpath "$DB_DIR/data" --logpath "$DB_DIR/mongod.log" \
    --pidfilepath "$DB_DIR/mongod.pid" --fork >/dev/null
  echo "• Test MongoDB started (127.0.0.1:$DB_PORT, data in .ux/.mongo)"
}

copy_backend() {
  [ -f "$SRC/server.js" ] || die "Backend not found at $SRC (set SHOTS_BACKEND_DIR)."
  mkdir -p "$BE"
  rsync -a --delete \
    --exclude '.env*' --exclude 'node_modules' --exclude '.git' --exclude 'tmp' --exclude 'tests' \
    --exclude 'uploads' --exclude '*.zip' --exclude '*.csv' --exclude '*.pdf' --exclude 'SECURITY_AUDIT*' \
    --exclude '*_AUDIT*.md' --exclude '_shots_*' \
    "$SRC/" "$BE/"
  ln -sfn "$SRC/node_modules" "$BE/node_modules"
  cp tool/shots_backend/guard.mjs "$BE/_shots_guard.mjs"
  cp tool/shots_backend/seed.mjs "$BE/_shots_seed.mjs"
  cp tool/shots_backend/logins.mjs "$BE/_shots_logins.mjs"
  # The guard must load before anything else in server.js.
  { echo "import './_shots_guard.mjs';"; cat "$BE/server.js"; } > "$BE/server.js.tmp" && mv "$BE/server.js.tmp" "$BE/server.js"
  if [ ! -f "$UX/.backend.env" ]; then
    {
      echo "MONGO_URI=mongodb://127.0.0.1:$DB_PORT/nizan_shots"
      echo "PORT=$API_PORT"
      echo "NODE_ENV=development"
      echo "JWT_SECRET=$(node -e 'console.log(require("crypto").randomBytes(32).toString("hex"))')"
      for flag in PORTFOLIO_REMINDERS PORTFOLIO_AUTOMATION REEL_REVIEWS MARKETING_REPORT_SCHEDULER VIDEO_THUMBS \
        BOOKING_INTEL_SWEEP MARKETING_EOD_REMINDERS; do echo "$flag=off"; done
    } > "$UX/.backend.env"
    chmod 600 "$UX/.backend.env"
  fi
  cp "$UX/.backend.env" "$BE/.env"
  grep -q "^MONGO_URI=mongodb://127.0.0.1:$DB_PORT/" "$BE/.env" || die "Refusing: the copy's .env does not point at the test database."
  # Nothing in the copy may point back at the real backend folder's .env.
  if grep -rlE "cloned_projects/backend/\.env" "$BE" --include='*.js' --exclude-dir=node_modules 2>/dev/null | grep -q .; then
    die "A backend file points at the real .env; not starting."
  fi
}

seed() {
  ( cd "$BE" && node _shots_seed.mjs "$@" )
}

start_api() {
  if api_up; then echo "• Backend copy already running on :$API_PORT"; return; fi
  if lsof -nP -iTCP:$API_PORT -sTCP:LISTEN >/dev/null 2>&1; then die "Port $API_PORT is busy with something else."; fi
  # Started directly (not in a subshell) so the pid file holds node itself and no pipe is left open.
  cd "$BE"
  nohup node server.js > "$UX/.backend.log" 2>&1 < /dev/null &
  echo $! > "$UX/.backend.pid"
  cd "$ROOT"
  for _ in $(seq 1 60); do api_up && break; sleep 1; done
  api_up || die "Backend copy did not start; see .ux/.backend.log"
  echo "• Backend copy running on http://localhost:$API_PORT (log: .ux/.backend.log)"
}

logins() {
  ( cd "$BE" && node _shots_logins.mjs "http://localhost:$API_PORT/api" "$UX/.auth" )
  printf 'API_BASE_URL=http://localhost:%s/api\n' "$API_PORT" > "$UX/shots.env"
}

stop_all() {
  if [ -f "$UX/.backend.pid" ]; then kill "$(cat "$UX/.backend.pid")" 2>/dev/null || true; rm -f "$UX/.backend.pid"; echo "• Backend copy stopped"; fi
  if [ -f "$DB_DIR/mongod.pid" ]; then kill "$(cat "$DB_DIR/mongod.pid")" 2>/dev/null || true; rm -f "$DB_DIR/mongod.pid"; echo "• Test MongoDB stopped"; fi
}

case "${1:-}" in
  start)
    start_mongo
    copy_backend
    seed --if-empty
    start_api
    logins
    echo "✔ Ready. Screenshots: SHOTS_ENV_FILE=.ux/shots.env tool/shots.sh <folder> all"
    ;;
  reseed)
    start_mongo
    copy_backend
    seed --wipe
    start_api
    logins
    ;;
  stop) stop_all ;;
  *) sed -n '2,20p' "$0" | sed -E 's/^# ?//'; exit 2 ;;
esac
