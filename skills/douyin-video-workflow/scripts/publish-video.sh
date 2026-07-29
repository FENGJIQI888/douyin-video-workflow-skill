#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo 'usage: publish-video.sh --input <video> --title <text> [--output-dir <directory> | --config delivery.conf] [--package --subtitle file.srt --cover cover.png --copy publish.md --checklist checklist.md --evidence-dir verify/Vn]' >&2
}
INPUT=''; TITLE=''; OUTPUT_DIR=''; CONFIG=''; PACKAGE=0
SUBTITLE=''; COVER=''; COPY_FILE=''; CHECKLIST=''; EVIDENCE_DIR=''
while [[ $# -gt 0 ]]; do
  case "$1" in
    --input) INPUT=${2-}; shift 2 ;;
    --title) TITLE=${2-}; shift 2 ;;
    --output-dir) OUTPUT_DIR=${2-}; shift 2 ;;
    --config) CONFIG=${2-}; shift 2 ;;
    --package) PACKAGE=1; shift ;;
    --subtitle) SUBTITLE=${2-}; shift 2 ;;
    --cover) COVER=${2-}; shift 2 ;;
    --copy) COPY_FILE=${2-}; shift 2 ;;
    --checklist) CHECKLIST=${2-}; shift 2 ;;
    --evidence-dir) EVIDENCE_DIR=${2-}; shift 2 ;;
    *) usage; exit 2 ;;
  esac
done
if [[ -n "$CONFIG" ]]; then
  [[ -z "$OUTPUT_DIR" && -f "$CONFIG" ]] || { echo 'use exactly one of --output-dir or --config' >&2; exit 2; }
  OUTPUT_DIR=$(sed -n -E 's/^[[:space:]]*DELIVERY_ROOT[[:space:]]*=[[:space:]]*"?([^"]*)"?[[:space:]]*$/\1/p' "$CONFIG" | tail -n1)
fi
[[ -f "$INPUT" && -n "$TITLE" && -n "$OUTPUT_DIR" ]] || { usage; exit 2; }
if (( PACKAGE == 1 )); then
  [[ -f "$SUBTITLE" && -f "$COVER" && -f "$COPY_FILE" && -f "$CHECKLIST" && -d "$EVIDENCE_DIR" ]] || {
    echo 'package mode requires subtitle, cover, copy, checklist, and evidence directory' >&2
    exit 2
  }
fi
for command_name in ffprobe shasum; do command -v "$command_name" >/dev/null || { echo "$command_name is required" >&2; exit 2; }; done
ffprobe -v error -select_streams v:0 -show_entries stream=codec_type -of csv=p=0 "$INPUT" | grep -qx video
ffprobe -v error -select_streams a:0 -show_entries stream=codec_type -of csv=p=0 "$INPUT" | grep -qx audio

SAFE_TITLE=$(printf '%s' "$TITLE" | tr -d '\r\n' | sed -E 's#[/:：|&\\]#-#g; s/[[:space:]]+/ /g; s/^ +//; s/ +$//')
[[ -n "$SAFE_TITLE" ]] || { echo 'title is empty after sanitization' >&2; exit 2; }
mkdir -p "$OUTPUT_DIR"
MAX=0
for path in "$OUTPUT_DIR"/[0-9][0-9][0-9]*; do
  [[ -e "$path" ]] || continue
  prefix=$(basename "$path"); prefix=${prefix:0:3}
  [[ "$prefix" =~ ^[0-9]{3}$ ]] || continue
  value=$((10#$prefix)); (( value > MAX )) && MAX=$value
done
NEXT=$((MAX + 1)); (( NEXT <= 999 )) || { echo 'sequence exceeds 999' >&2; exit 3; }
printf -v SEQUENCE '%03d' "$NEXT"
NAME="${SEQUENCE}${SAFE_TITLE}"

if (( PACKAGE == 0 )); then
  DEST="$OUTPUT_DIR/$NAME.mp4"
  [[ ! -e "$DEST" ]] || { echo "destination exists: $DEST" >&2; exit 3; }
  cp -p "$INPUT" "$DEST"
  [[ $(shasum -a 256 "$INPUT" | awk '{print $1}') == $(shasum -a 256 "$DEST" | awk '{print $1}') ]] || { rm -f "$DEST"; echo 'hash mismatch' >&2; exit 4; }
  printf '%s\n' "$DEST"
  exit 0
fi

DEST="$OUTPUT_DIR/$NAME"
[[ ! -e "$DEST" ]] || { echo "destination exists: $DEST" >&2; exit 3; }
TEMP_DIR=$(mktemp -d "$OUTPUT_DIR/.publish-package.XXXXXX")
cleanup() { [[ ! -d "$TEMP_DIR" ]] || rm -rf "$TEMP_DIR"; }
trap cleanup EXIT
cp -p "$INPUT" "$TEMP_DIR/$NAME.mp4"
cp -p "$SUBTITLE" "$TEMP_DIR/$NAME.srt"
cp -p "$COVER" "$TEMP_DIR/$(basename "$COVER")"
cp -p "$COPY_FILE" "$TEMP_DIR/发布文案.md"
cp -p "$CHECKLIST" "$TEMP_DIR/合规检查单.md"
cp -pR "$EVIDENCE_DIR" "$TEMP_DIR/验收证据"
[[ $(shasum -a 256 "$INPUT" | awk '{print $1}') == $(shasum -a 256 "$TEMP_DIR/$NAME.mp4" | awk '{print $1}') ]] || {
  echo 'hash mismatch' >&2
  exit 4
}
mv "$TEMP_DIR" "$DEST"
trap - EXIT
printf '%s\n' "$DEST"
