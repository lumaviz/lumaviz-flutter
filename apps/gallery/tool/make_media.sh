#!/bin/sh
# Renders the docs images and clips from the real widgets, then encodes them.
#
#   tool/make_media.sh            # from apps/gallery
#
# Needs ffmpeg and cwebp (brew install ffmpeg webp). Writes:
#   website/docs/assets/images/<name>.png   images for the site and READMEs
#   website/docs/assets/clips/<name>.mp4    clips for the site
#   website/docs/assets/clips/<name>.gif    clips for READMEs (GitHub, pub.dev)
#   packages/<pkg>/screenshots/<name>.webp  pub.dev screenshots
set -eu

cd "$(dirname "$0")/.."
for tool in ffmpeg cwebp; do
  command -v $tool >/dev/null || { echo "$tool is needed" >&2; exit 1; }
done

flutter test media/media_test.dart

root=../..
images=$root/website/docs/assets/images
clips=$root/website/docs/assets/clips
mkdir -p "$images" "$clips"

cp build/media/images/*.png "$images/"

for dir in build/media/frames/*; do
  name=$(basename "$dir")
  ffmpeg -loglevel error -y -framerate 30 -i "$dir/f_%04d.png" \
    -c:v libx264 -pix_fmt yuv420p -crf 24 -preset slow -movflags +faststart \
    "$clips/$name.mp4"
  # GIFs stay small for READMEs: 720 px wide, 12 fps, and the busy live
  # stream cut to 4 s.
  limit=""
  [ "$name" = live-stream ] && limit="-t 4"
  ffmpeg -loglevel error -y -framerate 30 -i "$dir/f_%04d.png" $limit \
    -vf "fps=12,scale=720:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=64:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
    "$clips/$name.gif"
done

webp() { # <image> <package> [name]
  cwebp -quiet -q 88 "build/media/images/$1.png" \
    -o "$root/packages/$2/screenshots/${3:-$1}.webp"
}
mkdir -p "$root/packages/lumaviz_charts/screenshots" \
  "$root/packages/lumaviz_gauges/screenshots" \
  "$root/packages/lumaviz_grid/screenshots"
for name in line-million line-area-step bar scatter time-axis live sparklines \
  custom-renderers line-area-step-dark; do
  webp "$name" lumaviz_charts
done
for name in radial-gauges linear-gauges; do
  webp "$name" lumaviz_gauges
done
for name in grid grid-groups grid-rtl-dark; do
  webp "$name" lumaviz_grid
done

ls -l "$images" "$clips"
du -sh "$root/packages/lumaviz_charts/screenshots" \
  "$root/packages/lumaviz_gauges/screenshots" \
  "$root/packages/lumaviz_grid/screenshots"
