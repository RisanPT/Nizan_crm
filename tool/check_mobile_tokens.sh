#!/usr/bin/env bash
# Fails if phone UI code hard-codes a colour, font size or corner radius instead of using a token.
#
# Scans every .dart file in lib/core/design/ and in any folder named "mobile" under lib/, for:
#   Color(0x…)                       -> use a colour token
#   fontSize: <number>               -> use a type token
#   BorderRadius.circular(<number>)  -> use a radius token
# Any file named tokens.dart (e.g. lib/features/portfolio/presentation/mobile/tokens.dart) is skipped: it is the
# one place where those values are written down. Comment lines are skipped too.
#
# Usage: tool/check_mobile_tokens.sh      (exit 0 = clean, 1 = hard-coded values found)
set -eo pipefail
cd "$(dirname "$0")/.."

targets=()
[ -d lib/core/design ] && targets+=(lib/core/design)
while IFS= read -r dir; do targets+=("$dir"); done < <(find lib -type d -name mobile | sort)

if [ ${#targets[@]} -eq 0 ]; then
  echo "check_mobile_tokens: nothing to check yet (no lib/core/design/ or */mobile/ folders)."
  exit 0
fi

pattern='Color\(0x|fontSize:[[:space:]]*[0-9.]|BorderRadius\.circular\([[:space:]]*[0-9.]'
hits=$(grep -rnE --include='*.dart' "$pattern" "${targets[@]}" \
  | grep -vE '^[^:]*/tokens\.dart:|^lib/core/design/tokens/[^:]+\.dart:' \
  | grep -vE '^[^:]+:[0-9]+:[[:space:]]*(//|/?\*)' || true)

if [ -z "$hits" ]; then
  echo "check_mobile_tokens: OK (${targets[*]})"
  exit 0
fi

count=$(printf '%s\n' "$hits" | wc -l | tr -d ' ')
echo "check_mobile_tokens: $count hard-coded value(s). Move the value into a tokens.dart file and use it from there:"
printf '%s\n' "$hits"
exit 1
