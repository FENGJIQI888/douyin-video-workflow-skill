#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo 'usage: extract-anchors.sh --script SCRIPT.md --words chatcut-words.json --audio voice-master.ext --output keyword_anchors.json [--episode text] [--fps 30] [--voice id] [--speed-ratio N]' >&2
}

SCRIPT=''; WORDS=''; AUDIO=''; OUTPUT=''; EPISODE=''; FPS=30; VOICE='unspecified'; SPEED_RATIO=1.0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --script) SCRIPT=${2-}; shift 2 ;;
    --words) WORDS=${2-}; shift 2 ;;
    --audio) AUDIO=${2-}; shift 2 ;;
    --output) OUTPUT=${2-}; shift 2 ;;
    --episode) EPISODE=${2-}; shift 2 ;;
    --fps) FPS=${2-}; shift 2 ;;
    --voice) VOICE=${2-}; shift 2 ;;
    --speed-ratio) SPEED_RATIO=${2-}; shift 2 ;;
    *) usage; exit 2 ;;
  esac
done
[[ -f "$SCRIPT" && -f "$WORDS" && -f "$AUDIO" && -n "$OUTPUT" ]] || { usage; exit 2; }
for command_name in python3 ffprobe; do
  command -v "$command_name" >/dev/null 2>&1 || { echo "$command_name is required" >&2; exit 2; }
done

DURATION=$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "$AUDIO")
ARGS=(
  --script "$SCRIPT"
  --words "$WORDS"
  --audio "$AUDIO"
  --output "$OUTPUT"
  --fps "$FPS"
  --voice "$VOICE"
  --speed-ratio "$SPEED_RATIO"
  --duration "$DURATION"
)
[[ -z "$EPISODE" ]] || ARGS+=(--episode "$EPISODE")
python3 "$(cd "$(dirname "$0")" && pwd -P)/extract_anchors.py" "${ARGS[@]}"
