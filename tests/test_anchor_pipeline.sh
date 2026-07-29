#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SKILL="$ROOT/skills/douyin-video-workflow"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

PROJECT=$(bash "$SKILL/scripts/new-video-project.sh" --title '锚点验收测试' --root "$TMP" --ratio 16:9 --duration 2)
perl -0pi -e 's/- Current candidate version:/- Current candidate version: V1/' "$PROJECT/PROJECT_STATE.md"

printf '%s\n' '# Script' '' '## Hook' '' '先看『结果』，再讲『方法』。' > "$PROJECT/SCRIPT.md"
ffmpeg -v error -f lavfi -i 'sine=frequency=880:sample_rate=48000:duration=2' \
  -filter:a 'loudnorm=I=-16:TP=-2:LRA=7' -c:a pcm_s16le \
  "$PROJECT/assets/audio/voice-master-VO_LOCKED_DO_NOT_TRIM.wav"

cat > "$PROJECT/timeline/chatcut-words.json" <<'JSON'
{
  "time_unit": "seconds",
  "words": [
    {"text": "先看", "start_s": 0.00, "end_s": 0.20},
    {"text": "结果", "start_s": 0.20, "end_s": 0.45},
    {"text": "再讲", "start_s": 0.70, "end_s": 0.90},
    {"text": "方法", "start_s": 1.00, "end_s": 1.25}
  ]
}
JSON

bash "$SKILL/scripts/extract-anchors.sh" \
  --script "$PROJECT/SCRIPT.md" \
  --words "$PROJECT/timeline/chatcut-words.json" \
  --audio "$PROJECT/assets/audio/voice-master-VO_LOCKED_DO_NOT_TRIM.wav" \
  --output "$PROJECT/keyword_anchors.json" \
  --voice doubao:xiaohe \
  --speed-ratio 1.07

[[ $(jq '.anchors | length' "$PROJECT/keyword_anchors.json") -eq 2 ]]
[[ $(jq -r '.anchors[0].keyword' "$PROJECT/keyword_anchors.json") == '结果' ]]
[[ $(jq '.anchors[0].frame' "$PROJECT/keyword_anchors.json") -eq 6 ]]
HASH=$(jq -r '.audio.sha256' "$PROJECT/keyword_anchors.json")

cat > "$PROJECT/timeline/chatcut-timeline-export.json" <<JSON
{
  "version": 1,
  "fps": 30,
  "audio_sha256": "$HASH",
  "motion_events": [
    {"anchor_id": "A01", "target": "MG-A01", "frame": 6},
    {"anchor_id": "A02", "target": "MG-A02", "frame": 30}
  ],
  "sfx_cues": [
    {"anchor_id": "A01", "cue": "library:click", "frame": 7},
    {"anchor_id": "A02", "cue": "library:whoosh", "frame": 28}
  ]
}
JSON

bash "$SKILL/scripts/check-anchors.sh" \
  "$PROJECT/keyword_anchors.json" \
  "$PROJECT/timeline/chatcut-timeline-export.json" \
  "$PROJECT/verify/anchor-pass.md"
grep -Fq 'PASS' "$PROJECT/verify/anchor-pass.md"

jq '.motion_events[0].frame = 20' "$PROJECT/timeline/chatcut-timeline-export.json" > "$PROJECT/timeline/chatcut-timeline-bad.json"
if bash "$SKILL/scripts/check-anchors.sh" \
  "$PROJECT/keyword_anchors.json" \
  "$PROJECT/timeline/chatcut-timeline-bad.json" \
  "$PROJECT/verify/anchor-fail.md"; then
  echo 'expected out-of-tolerance anchor check to fail' >&2
  exit 1
fi
grep -Fq 'differs by 14 frames' "$PROJECT/verify/anchor-fail.md"

ffmpeg -v error \
  -f lavfi -i 'color=c=black:s=1920x1080:r=30:d=2' \
  -i "$PROJECT/assets/audio/voice-master-VO_LOCKED_DO_NOT_TRIM.wav" \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p -r 30 \
  -c:a aac -b:a 192k -shortest \
  "$PROJECT/renders/final-V1.mp4"

bash "$SKILL/scripts/verify-episode.sh" \
  "$PROJECT" "$PROJECT/renders/final-V1.mp4" \
  --ratio 16:9 --duration-min 1 --duration-max 3 --version V1
grep -Fq -- '- Overall: PASS' "$PROJECT/verify/V1/TECHNICAL_VERIFICATION.md"
[[ -s "$PROJECT/verify/V1/contact-sheet.jpg" ]]

printf '1\n00:00:00,000 --> 00:00:01,000\n测试\n' > "$PROJECT/publish/final.srt"
printf 'cover fixture\n' > "$PROJECT/publish/cover.png"
DELIVERY="$TMP/delivery"
mkdir -p "$DELIVERY/008旧目录"
printf 'legacy\n' > "$DELIVERY/009旧文件.mp4"
PACKAGE=$(bash "$SKILL/scripts/publish-video.sh" \
  --input "$PROJECT/renders/final-V1.mp4" \
  --title '锚点：验收测试' \
  --output-dir "$DELIVERY" \
  --package \
  --subtitle "$PROJECT/publish/final.srt" \
  --cover "$PROJECT/publish/cover.png" \
  --copy "$PROJECT/PUBLISH_PACKAGE.md" \
  --checklist "$PROJECT/COMPLIANCE_CHECKLIST.md" \
  --evidence-dir "$PROJECT/verify/V1")
[[ $(basename "$PACKAGE") == '010锚点-验收测试' ]]
[[ -f "$PACKAGE/010锚点-验收测试.mp4" ]]
[[ -f "$PACKAGE/010锚点-验收测试.srt" ]]
[[ -d "$PACKAGE/验收证据" ]]

echo 'anchor and episode pipeline: PASS'
