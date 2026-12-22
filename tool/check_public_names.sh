#!/bin/sh
# Fails when two packages declare a public type with the same name.
#
# An app that imports both packages would then get an "ambiguous import"
# error, as happened with LvMarkerShape in charts and gauges (see #15). It
# checks classes, enums, mixins, typedefs and extensions under each
# package's lib/, exported or not: a private name starts with an underscore.
set -eu
cd "$(dirname "$0")/.."
decl='^(abstract |sealed |final |base |interface |mixin )*(class|enum|mixin|typedef|extension type|extension) [A-Za-z][A-Za-z0-9_]*'
clashes=$(
  for pkg in packages/*/; do
    [ -d "${pkg}lib" ] || continue
    name=$(basename "$pkg")
    grep -rhoE "$decl" "${pkg}lib" --include='*.dart' |
      awk -v pkg="$name" '{print $NF, pkg}' |
      sort -u
  done |
    awk '{ pkgs[$1] = pkgs[$1] " " $2; n[$1]++ }
         END { for (t in n) if (n[t] > 1) print t ":" pkgs[t] }' |
    sort
)
if [ -n "$clashes" ]; then
  echo "These public type names are declared in more than one package:"
  echo "$clashes"
  echo "Rename one of each, for example with the package's area in the name (LvGaugeMarkerShape)."
  exit 1
fi
echo "Public type names: no clashes between packages"
