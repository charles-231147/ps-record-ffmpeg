#!/usr/bin/env bash
# Runs the built ffmpeg through the same kinds of steps as PS Record (legacy)'s export: a concat
# list of JPEGs, a looped final picture, scale/pad/fps/trim, a blend fade, tpad, H.264 in MP4.
#   ./smoke.sh path/to/ffmpeg
set -euo pipefail
FF="$1"
HERE="$(cd "$(dirname "$0")" && pwd)"
D="$(mktemp -d)"
for name in a b c; do cp "$HERE/smoke.jpg" "$D/$name.jpg"; done
printf "file '%s'\nduration 0.1\nfile '%s'\nduration 0.1\nfile '%s'\n" "$D/a.jpg" "$D/b.jpg" "$D/c.jpg" > "$D/list.txt"

fit="scale=128:128:force_original_aspect_ratio=decrease,pad=128:128:(ow-iw)/2:(oh-ih)/2:color=0x000000,setsar=1,format=yuv420p"
"$FF" -hide_banner -y \
  -f concat -safe 0 -i "$D/list.txt" \
  -loop 1 -framerate 30 -i "$D/c.jpg" \
  -loop 1 -framerate 30 -i "$D/c.jpg" \
  -filter_complex "[0:v]fps=30,$fit,trim=end_frame=9,setpts=PTS-STARTPTS[m];[1:v]$fit,trim=end_frame=15,setpts=PTS-STARTPTS[a];[2:v]$fit,trim=end_frame=15,setpts=PTS-STARTPTS[b];[a][b]blend=all_expr='A+(B-A)*min(1,(N+1)/15)'[f];[m][f]concat=n=2:v=1:a=0,tpad=stop_mode=clone:stop_duration=0.5,format=yuv420p[o]" \
  -map "[o]" -r 30 -c:v libx264 -preset medium -b:v 1M -pix_fmt yuv420p -movflags +faststart -f mp4 \
  -progress pipe:1 "$D/out.mp4" > "$D/progress.txt"

grep -q "progress=end" "$D/progress.txt"
size=$(wc -c < "$D/out.mp4")
[ "$size" -gt 1000 ] || { echo "output too small: $size bytes" >&2; exit 1; }
head -c 12 "$D/out.mp4" | grep -q ftyp
echo "smoke test passed ($size bytes)"
