#!/bin/sh
# Runs the chart scenarios for each candidate on one device, in profile mode,
# one fresh process per candidate.
#
#   tool/run_bench.sh <device-id> [label] [candidates]
#
# Device ids come from `flutter devices`. Results: results/<label>-<candidate>.jsonl,
# with the full run log next to it. Compare with `dart run tool/compare.dart <label>`.
# Set POINTS (default 1000000), CAP_SECONDS (default 20) and STEPS (default 120)
# in the environment.
# Keep the window visible and the machine idle: a hidden window gets no frames.
set -eu

device=${1:?"usage: tool/run_bench.sh <device-id> [label] [candidates]"}
label=${2:-$device}
candidates=${3:-"lumaviz columns mapped naive fl_chart"}

cd "$(dirname "$0")/.."
mkdir -p results

for candidate in $candidates; do
  log="results/$label-$candidate.log"
  out="results/$label-$candidate.jsonl"
  echo "== $label: $candidate (log: $log)"
  flutter run --profile -d "$device" \
    --dart-define=CANDIDATE="$candidate" \
    --dart-define=POINTS="${POINTS:-1000000}" \
    --dart-define=CAP_SECONDS="${CAP_SECONDS:-20}" \
    --dart-define=STEPS="${STEPS:-120}" \
    >"$log" 2>&1 </dev/null || true
  grep -o '@@BENCH@@ .*' "$log" | sed 's/^@@BENCH@@ //' >"$out" || true
  if grep -q '"type":"done"' "$out"; then
    echo "   done: $(wc -l <"$out" | tr -d ' ') results"
  else
    echo "   INCOMPLETE: see $log" >&2
  fi
done
