#!/usr/bin/env bash
# Screenshots of the Flutter web app at phone, tablet and desktop sizes, for before/after comparison.
#
#   tool/shots.sh <folder-name>   build web, serve it, screenshot every route in tool/shots_routes.txt at
#                                 360x800, 390x844, 430x932, 560x900, 1024x768 and 1440x900 into .ux/<folder-name>/
#                                 (open .ux/<folder-name>/index.html to see them side by side)
#   tool/shots.sh <folder-name> all | <role…>
#                                 the same per role, signed in as that role's test user, with the routes in
#                                 tool/shots_routes/<role>.txt, into .ux/<folder-name>/<role>/. Needs the local test
#                                 backend: tool/shots_backend.sh start, and SHOTS_ENV_FILE=.ux/shots.env for the build.
#   tool/shots.sh --login         open Chrome on the app; you sign in yourself; the login is saved in
#                                 .ux/.auth/ for later runs (every route except /login needs it)
#
# Options (environment variables):
#   SHOTS_SKIP_BUILD=1            reuse the last build in .ux/_web
#   SHOTS_ENV_FILE=.env.local     the --dart-define-from-file for the build (sets the API URL)
#   SHOTS_ROUTES=tool/shots_routes.txt
#   SHOTS_WAIT_MS=2500            extra wait after a page settles, before its screenshot
#   SHOTS_PORT=8765               fixed, so the saved login keeps working
#   SHOTS_SIZES=360,390           only these widths
#   SHOTS_JOBS=3                  screen sizes shot in parallel
#   SHOTS_BOTTOM=0                skip the extra "scrolled to the end" shot on phone sizes
#   SHOTS_BROWSER=chrome          "chrome" = your installed Google Chrome; "chromium" = Playwright's own
#
# Needs Flutter, Node 18+ and Google Chrome. The first run installs playwright-core (the library only, no
# browsers) into .ux/.tooling. Flutter web draws on a canvas, so on every page the script turns on Flutter's
# semantics tree; Playwright (and the Playwright MCP server) can then find and tap widgets by their labels.
set -eo pipefail
cd "$(dirname "$0")/.."
ROOT=$(pwd)
PW_VERSION=1.66.1

usage() {
  sed -n '2,30p' "$0" | sed -E 's/^# ?//'
  exit 2
}

mode=shoot
name=
roles=()
case "${1:-}" in
  "" | -h | --help) usage ;;
  --login) mode=login ;;
  *)
    name="$1"
    if [[ ! "$name" =~ ^[A-Za-z0-9._-]+$ ]]; then
      echo "Folder name may only use letters, digits, '.', '_' and '-'." >&2
      exit 2
    fi
    shift
    roles=("$@")
    for r in "${roles[@]}"; do
      if [ "$r" != all ] && [ ! -f "tool/shots_routes/$r.txt" ]; then
        echo "No routes for role '$r' (tool/shots_routes/$r.txt)." >&2
        exit 2
      fi
    done
    ;;
esac

# 1. Playwright library (uses your Chrome, so no browser download).
if [ ! -f .ux/.tooling/node_modules/playwright-core/package.json ]; then
  echo "• Installing playwright-core@$PW_VERSION into .ux/.tooling (one time)…"
  mkdir -p .ux/.tooling
  npm install --prefix .ux/.tooling --no-audit --no-fund --silent "playwright-core@$PW_VERSION"
fi

# 2. Web build into .ux/_web (build/web is left alone).
ENV_FILE="${SHOTS_ENV_FILE:-.env.local}"
if { [ "${SHOTS_SKIP_BUILD:-0}" = 1 ] || [ "$mode" = login ]; } && [ -f .ux/_web/index.html ]; then
  echo "• Reusing the last web build (.ux/_web)"
else
  if [ -f "$ENV_FILE" ]; then
    echo "• flutter build web with $ENV_FILE → .ux/_web"
    flutter build web --release --no-web-resources-cdn --dart-define-from-file="$ENV_FILE" -o "$ROOT/.ux/_web"
  else
    echo "! $ENV_FILE not found: building without it (the app will call http://localhost:5001/api)"
    flutter build web --release --no-web-resources-cdn -o "$ROOT/.ux/_web"
  fi
fi

# 3. Serve + screenshot (or sign in).
exec node tool/shots.mjs "$mode" "$name" "${roles[@]}"
