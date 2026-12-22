#!/bin/sh
# ADR-0001: component packages import package:flutter/widgets.dart only.
# Material and Cupertino belong in the two adapter packages.
set -eu
cd "$(dirname "$0")/.."
found=$(grep -rnE "package:(flutter/(material|cupertino)\.dart|material_ui/|cupertino_ui/)" \
  packages/lumaviz_core packages/lumaviz_charts packages/lumaviz_grid packages/lumaviz_gauges \
  --include='*.dart' || true)
if [ -n "$found" ]; then
  echo "Component packages must not import Material or Cupertino (ADR-0001):"
  echo "$found"
  exit 1
fi
echo "Widgets layer only: ok"
