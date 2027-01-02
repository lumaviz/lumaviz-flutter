#!/bin/sh
# Renders a picture of every sample, light and dark, from the real widgets.
#
#   tool/make_samples.sh          # from apps/gallery
#
# Needs cwebp (brew install webp). Writes:
#   website/docs/assets/samples/<group>-<name>.webp   and -dark.webp
#   website/docs/assets/samples/banner.webp           for the READMEs, and .png for link previews
set -eu

cd "$(dirname "$0")/.."
command -v cwebp >/dev/null || { echo "cwebp is needed" >&2; exit 1; }

rm -rf build/media/samples
flutter test media/samples_test.dart

out=../../website/docs/assets/samples
mkdir -p "$out"
ls build/media/samples/*.png | xargs -P 4 -I{} sh -c \
  'cwebp -quiet -q 86 -m 6 "$1" -o "$2/$(basename "$1" .png).webp"' _ {} "$out"
# Link previews on other sites need a PNG.
cp build/media/samples/banner.png "$out/banner.png"
du -sh "$out"
