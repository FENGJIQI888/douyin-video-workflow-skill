#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SKILL="$ROOT/skills/douyin-video-workflow"
CHECKER="$SKILL/scripts/check-environment.sh"

[[ -x "$CHECKER" ]]

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin"
mkdir -p "$TMP/home/.codex/skills" "$TMP/home/.agents/skills"

set +e
HOME="$TMP/home" CODEX_HOME="$TMP/home/.codex" PATH="$TMP/bin:/usr/bin:/bin" "$CHECKER" >"$TMP/missing.out" 2>&1
STATUS=$?
set -e
[[ $STATUS -eq 3 ]]
grep -Fq 'BLOCKED' "$TMP/missing.out"
grep -Fq 'ChatCut' "$TMP/missing.out"
grep -Fq 'HyperFrames' "$TMP/missing.out"
grep -Fq 'Ask the user whether to install' "$TMP/missing.out"

for command_name in chatcut hyperframes ffmpeg ffprobe jq; do
  printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/$command_name"
  chmod +x "$TMP/bin/$command_name"
done
HOME="$TMP/home" CODEX_HOME="$TMP/home/.codex" PATH="$TMP/bin:/usr/bin:/bin" "$CHECKER" >"$TMP/ready.out"
grep -Fq 'READY' "$TMP/ready.out"

grep -Fq 'ChatCut 强制用于' "$SKILL/SKILL.md"
grep -Fq 'HyperFrames 强制用于' "$SKILL/SKILL.md"
grep -Fq '不得生成降级版成片' "$SKILL/SKILL.md"
grep -Fq '禁止以 FFmpeg 拼接静态 PNG 幻灯片' "$SKILL/SKILL.md"
grep -Fq '每 1.5–2.5 秒创建一个有效视觉事件' "$SKILL/references/workflow.md"
grep -Fq '不得超过 0.8 秒' "$SKILL/references/workflow.md"
grep -Fq '一个主视觉重点' "$SKILL/references/workflow.md"
grep -Fq '最小替换' "$SKILL/references/workflow.md"
grep -Fq '主体只被暗示，或显示得太小' "$SKILL/references/feedback-routing.md"
grep -Fq '文稿确认' "$SKILL/SKILL.md"
grep -Fq '旁白确认' "$SKILL/SKILL.md"
grep -Fq '样片确认' "$SKILL/SKILL.md"
grep -Fq '终版确认' "$SKILL/SKILL.md"
grep -Fq 'keyword_anchors.json' "$SKILL/references/workflow.md"
grep -Fq '140–196' "$SKILL/SKILL.md"
[[ -x "$SKILL/scripts/extract-anchors.sh" ]]
[[ -x "$SKILL/scripts/check-anchors.sh" ]]
[[ -x "$SKILL/scripts/verify-episode.sh" ]]
grep -Fq 'Original user wording / reference' "$SKILL/assets/templates/ITERATION_FEEDBACK.md"
grep -Fq 'Scan the surrounding 2–3 seconds' "$SKILL/assets/templates/ITERATION_FEEDBACK.md"
grep -Fq '待复现' "$SKILL/assets/templates/ITERATION_FEEDBACK.md"
grep -Fq 'SFX evidence' "$SKILL/assets/templates/VERIFICATION.md"

echo 'strict production standard: PASS'
