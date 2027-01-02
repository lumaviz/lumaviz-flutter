#!/bin/sh
# Fails if a package's tests run less of its code than its floor: 90% of the
# lines of lumaviz_core, 80% of the others' (docs/plan.md).
# Reads what `dart run melos run test:coverage` wrote.
set -eu
cd "$(dirname "$0")/.."
status=0
for package in packages/*/; do
  name=$(basename "$package")
  [ -d "$package/test" ] || continue
  floor=80
  [ "$name" = lumaviz_core ] && floor=90
  report="$package/coverage/lcov.info"
  if [ ! -f "$report" ]; then
    echo "$name: no coverage report. Run: dart run melos run test:coverage"
    status=1
    continue
  fi
  awk -F: -v name="$name" -v floor="$floor" '
    $1 == "LF" { lines += $2 }
    $1 == "LH" { hit += $2 }
    END {
      share = lines ? 100 * hit / lines : 0
      low = share < floor
      printf "%s: %.1f%% of %d lines (floor %d%%)%s\n",
        name, share, lines, floor, low ? ": too low" : ""
      exit low
    }' "$report" || status=1
done
exit $status
