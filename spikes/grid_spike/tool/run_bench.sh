#!/bin/sh
# Runs the grid scenarios for each candidate on one device, in profile mode,
# one fresh process per candidate.
#
#   tool/run_bench.sh <device-id> [label] [candidates]
#
# Device ids come from `flutter devices`. The label names the result files
# (default: the device id). Results: results/<label>-<candidate>.jsonl, with
# the full run log next to it. Compare with `dart run tool/compare.dart`.
# Set CELLS=text|textNoBoundary|leaf|leafBoundary|canvas to pick candidate B's cell mode.
set -eu

device=${1:?"usage: tool/run_bench.sh <device-id> [label] [candidates]"}
label=${2:-$device}
candidates=${3:-"a b"}

cd "$(dirname "$0")/.."
mkdir -p results

for candidate in $candidates; do
  log="results/$label-$candidate.log"
  out="results/$label-$candidate.jsonl"
  echo "== $label: candidate $candidate (log: $log)"
  flutter run --profile -d "$device" -t lib/bench_main.dart \
    --dart-define=CANDIDATE="$candidate" --dart-define=CELLS="${CELLS:-text}" \
    >"$log" 2>&1 </dev/null || true
  grep -o '@@SPIKE@@ .*' "$log" | sed 's/^@@SPIKE@@ //' >"$out" || true
  if grep -q '"type":"done"' "$out"; then
    echo "   done: $(wc -l <"$out" | tr -d ' ') results"
  else
    echo "   INCOMPLETE: see $log" >&2
  fi
done
