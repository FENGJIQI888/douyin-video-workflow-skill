#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo 'usage: verify-episode.sh <episode-directory> <final.mp4> [--ratio 16:9|9:16|3:4] [--duration-min N --duration-max N] [--version Vn] [--anchors file] [--timeline file]' >&2
}

[[ $# -ge 2 ]] || { usage; exit 2; }
EPISODE=$1
VIDEO=$2
shift 2
RATIO=''; DURATION_MIN=''; DURATION_MAX=''; VERSION=''; ANCHORS=''; TIMELINE=''
while [[ $# -gt 0 ]]; do
  case "$1" in
    --ratio) RATIO=${2-}; shift 2 ;;
    --duration-min) DURATION_MIN=${2-}; shift 2 ;;
    --duration-max) DURATION_MAX=${2-}; shift 2 ;;
    --version) VERSION=${2-}; shift 2 ;;
    --anchors) ANCHORS=${2-}; shift 2 ;;
    --timeline) TIMELINE=${2-}; shift 2 ;;
    *) usage; exit 2 ;;
  esac
done
[[ -d "$EPISODE" && -f "$VIDEO" ]] || { usage; exit 2; }
for command_name in ffmpeg ffprobe jq python3; do
  command -v "$command_name" >/dev/null 2>&1 || { echo "$command_name is required" >&2; exit 2; }
done
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd -P)
[[ -n "$VERSION" ]] || VERSION=$(basename "${VIDEO%.*}" | tr -cd '[:alnum:]_.-')
[[ -n "$VERSION" ]] || { echo 'unable to derive verification version' >&2; exit 2; }
OUT="$EPISODE/verify/$VERSION"
mkdir -p "$OUT/scene-boundaries"
[[ -n "$ANCHORS" ]] || ANCHORS="$EPISODE/keyword_anchors.json"
[[ -n "$TIMELINE" ]] || TIMELINE="$EPISODE/timeline/chatcut-timeline-export.json"

ffprobe -v error -show_streams -show_format -of json "$VIDEO" > "$OUT/ffprobe.json"
if ffmpeg -v error -i "$VIDEO" -f null - >"$OUT/decode.log" 2>&1; then
  printf 'passed\n' > "$OUT/decode.status"
else
  printf 'failed\n' > "$OUT/decode.status"
fi
ffmpeg -hide_banner -i "$VIDEO" -af 'silencedetect=noise=-40dB:d=0.8' -f null - >"$OUT/silence.log" 2>&1 || true
ffmpeg -hide_banner -i "$VIDEO" -af 'loudnorm=I=-16:TP=-1.5:LRA=11:print_format=json' -f null - >"$OUT/loudness.log" 2>&1 || true

DURATION=$(jq -r '.format.duration // 1' "$OUT/ffprobe.json")
INTERVAL=$(awk -v duration="$DURATION" 'BEGIN { value=duration/12; if (value < 0.05) value=0.05; printf "%.6f", value }')
ffmpeg -v error -i "$VIDEO" -vf "fps=1/$INTERVAL,scale=320:-2,tile=4x3:padding=4:margin=4" -frames:v 1 -y "$OUT/contact-sheet.jpg"
ffmpeg -v error -i "$VIDEO" -vf "select='gt(scene,0.35)',scale=640:-2" -fps_mode vfr -y "$OUT/scene-boundaries/scene-%03d.png" || true

ANCHORS_STATUS='PASS'
if ! bash "$SCRIPT_DIR/check-anchors.sh" "$ANCHORS" "$TIMELINE" "$OUT/anchors-diff.md"; then
  ANCHORS_STATUS='FAIL'
  [[ -f "$OUT/anchors-diff.md" ]] || printf '# Anchor Diff\n\nFAIL: anchor inputs missing or invalid.\n' > "$OUT/anchors-diff.md"
fi

ARGS=(
  --episode "$EPISODE"
  --video "$VIDEO"
  --evidence "$OUT"
  --anchors-status "$ANCHORS_STATUS"
)
[[ -z "$RATIO" ]] || ARGS+=(--ratio "$RATIO")
[[ -z "$DURATION_MIN" ]] || ARGS+=(--duration-min "$DURATION_MIN")
[[ -z "$DURATION_MAX" ]] || ARGS+=(--duration-max "$DURATION_MAX")
python3 "$SCRIPT_DIR/verify_episode.py" "${ARGS[@]}"
printf '%s\n' "$OUT"
