#!/usr/bin/env bash
set -euo pipefail

[[ $# -ge 2 ]] || {
  echo 'usage: check-anchors.sh <keyword_anchors.json> <chatcut-timeline-export.json> [output.md]' >&2
  exit 2
}
ANCHORS=$1
TIMELINE=$2
OUTPUT=${3-}
ARGS=("$ANCHORS" "$TIMELINE")
[[ -z "$OUTPUT" ]] || ARGS+=(--output "$OUTPUT")
python3 "$(cd "$(dirname "$0")" && pwd -P)/check_anchors.py" "${ARGS[@]}"
