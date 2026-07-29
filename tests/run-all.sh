#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
SKILL="$ROOT/skills/douyin-video-workflow"

if [[ -n "${SKILL_VALIDATOR:-}" ]]; then
  python3 "$SKILL_VALIDATOR" "$SKILL"
fi
bash -n "$SKILL"/scripts/*.sh
for python_file in "$SKILL"/scripts/*.py; do
  python3 -c 'import ast, pathlib, sys; ast.parse(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))' "$python_file"
done

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
PROJECT=$(bash "$SKILL/scripts/new-video-project.sh" --title '测试：视频' --root "$TMP" --ratio 9:16 --duration 45)
[[ -f "$PROJECT/PROJECT_STATE.md" ]]
grep -Fq '9:16' "$PROJECT/PROJECT_BRIEF.md"
grep -Fq '45 seconds' "$PROJECT/PROJECT_BRIEF.md"

bash "$ROOT/tests/test_strict_standard.sh"
bash "$ROOT/tests/test_anchor_pipeline.sh"

if grep -R -n -E '/Users/[^/< ]+|[A-Za-z]:\\Users\\|BEGIN (RSA|OPENSSH|EC) PRIVATE KEY|api[_-]?key[[:space:]]*[:=]|(access|refresh)[_-]?token[[:space:]]*[:=]|client[_-]?secret[[:space:]]*[:=]|@[A-Za-z0-9.-]*\.(com|cn)' "$ROOT" --exclude-dir=.git --exclude='run-all.sh'; then
  echo 'potential personal path, email, or secret found' >&2
  exit 1
fi

if find "$ROOT" -path "$ROOT/.git" -prune -o -type f \( \
  -name '.env' -o \
  -name '.env.*' -o \
  -iname '*cookie*' -o \
  -iname '*credential*' -o \
  -iname '*secret*' -o \
  -name '*.pem' -o \
  -name '*.key' -o \
  -name '*.sqlite*' -o \
  -name '*.db' \
\) -print | grep -q .; then
  echo 'potential credential or local-state file found' >&2
  exit 1
fi

echo 'open-source skill checks: PASS'
