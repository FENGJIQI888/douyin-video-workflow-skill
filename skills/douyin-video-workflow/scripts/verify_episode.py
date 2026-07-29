#!/usr/bin/env python3
"""Evaluate media hard gates and project-state lint for one episode."""

from __future__ import annotations

import argparse
import json
import re
import sys
from fractions import Fraction
from pathlib import Path


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--episode", required=True)
    parser.add_argument("--video", required=True)
    parser.add_argument("--evidence", required=True)
    parser.add_argument("--ratio", choices=("16:9", "9:16", "3:4"))
    parser.add_argument("--duration-min", type=float)
    parser.add_argument("--duration-max", type=float)
    parser.add_argument("--anchors-status", choices=("PASS", "FAIL"), required=True)
    return parser.parse_args()


def extract_loudness(path: Path) -> tuple[float | None, float | None]:
    text = path.read_text(encoding="utf-8", errors="replace")
    objects = re.findall(r"\{\s*\"input_i\".*?\}", text, flags=re.S)
    if not objects:
        return None, None
    try:
        payload = json.loads(objects[-1])
        return float(payload["input_i"]), float(payload["input_tp"])
    except (KeyError, TypeError, ValueError, json.JSONDecodeError):
        return None, None


def field_values(text: str, english: str, chinese: str) -> list[str]:
    pattern = rf"^\s*-\s*(?:{re.escape(english)}|{re.escape(chinese)})\s*[:：]\s*(.*?)\s*$"
    return re.findall(pattern, text, flags=re.M | re.I)


def main() -> None:
    args = parse_args()
    episode = Path(args.episode)
    video = Path(args.video)
    evidence = Path(args.evidence)
    probe = json.loads((evidence / "ffprobe.json").read_text(encoding="utf-8"))
    checks: list[tuple[str, str, str]] = []
    warnings: list[str] = []

    video_streams = [stream for stream in probe.get("streams", []) if stream.get("codec_type") == "video"]
    audio_streams = [stream for stream in probe.get("streams", []) if stream.get("codec_type") == "audio"]
    video_stream = video_streams[0] if video_streams else {}
    audio_stream = audio_streams[0] if audio_streams else {}
    checks.append(("Video stream", "PASS" if video_streams else "FAIL", str(video_stream.get("codec_name", "missing"))))
    checks.append(("Audio stream", "PASS" if audio_streams else "FAIL", str(audio_stream.get("codec_name", "missing"))))
    checks.append(("Video codec H.264", "PASS" if video_stream.get("codec_name") == "h264" else "FAIL", str(video_stream.get("codec_name", "missing"))))
    checks.append(("Audio codec AAC", "PASS" if audio_stream.get("codec_name") == "aac" else "FAIL", str(audio_stream.get("codec_name", "missing"))))

    try:
        fps = float(Fraction(video_stream.get("avg_frame_rate", video_stream.get("r_frame_rate", "0/1"))))
    except (ValueError, ZeroDivisionError):
        fps = 0.0
    checks.append(("Frame rate 30fps", "PASS" if abs(fps - 30.0) <= 0.01 else "FAIL", f"{fps:.4f}"))

    width = int(video_stream.get("width", 0) or 0)
    height = int(video_stream.get("height", 0) or 0)
    expected = {"16:9": (1920, 1080), "9:16": (1080, 1920), "3:4": (1080, 1440)}
    if args.ratio:
        checks.append(
            (
                f"Resolution {args.ratio}",
                "PASS" if (width, height) == expected[args.ratio] else "FAIL",
                f"{width}x{height}; expected {expected[args.ratio][0]}x{expected[args.ratio][1]}",
            )
        )

    duration = float(probe.get("format", {}).get("duration", 0) or 0)
    if args.duration_min is not None:
        checks.append(("Duration minimum", "PASS" if duration >= args.duration_min else "FAIL", f"{duration:.3f}s >= {args.duration_min:.3f}s"))
    if args.duration_max is not None:
        checks.append(("Duration maximum", "PASS" if duration <= args.duration_max else "FAIL", f"{duration:.3f}s <= {args.duration_max:.3f}s"))

    decode_text = (evidence / "decode.log").read_text(encoding="utf-8", errors="replace")
    decode_pass = (evidence / "decode.status").read_text(encoding="utf-8").strip() == "passed"
    checks.append(("Full decode", "PASS" if decode_pass else "FAIL", "0 decode errors" if decode_pass else decode_text[-240:]))

    loudness_i, true_peak = extract_loudness(evidence / "loudness.log")
    checks.append(
        (
            "Integrated loudness -16±1 LUFS",
            "PASS" if loudness_i is not None and -17.0 <= loudness_i <= -15.0 else "FAIL",
            "unreadable" if loudness_i is None else f"{loudness_i:.2f} LUFS",
        )
    )
    checks.append(
        (
            "True peak ≤ -1.5 dBTP",
            "PASS" if true_peak is not None and true_peak <= -1.5 else "FAIL",
            "unreadable" if true_peak is None else f"{true_peak:.2f} dBTP",
        )
    )
    silence_count = len(re.findall(r"silence_start:", (evidence / "silence.log").read_text(encoding="utf-8", errors="replace")))
    warnings.append(f"{silence_count} silence event(s) at least 0.8s detected; each event requires human intent review.")
    checks.append(("Anchor diff and SFX coverage", args.anchors_status, "see anchors-diff.md"))

    state_path = episode / "PROJECT_STATE.md"
    if not state_path.is_file():
        checks.append(("PROJECT_STATE.md", "FAIL", "missing"))
    else:
        state = state_path.read_text(encoding="utf-8")
        candidates = field_values(state, "Current candidate version", "当前候选版本")
        valid_candidate = len(candidates) == 1 and bool(candidates[0]) and candidates[0].lower() not in ("none", "n/a", "待定")
        checks.append(("Unique current candidate version", "PASS" if valid_candidate else "FAIL", ", ".join(candidates) if candidates else "missing"))
        statuses = field_values(state, "Current status", "当前状态")
        status = statuses[0] if len(statuses) == 1 else ""
        delivered = status.lower() == "delivered" or "已交付" in status
        if delivered:
            stage = state.split("## Stage evidence", 1)
            if len(stage) == 1:
                stage = state.split("## 阶段证据", 1)
            unchecked = re.findall(r"^\s*-\s*\[\s\]\s+(.+)$", stage[1] if len(stage) > 1 else "", flags=re.M)
            checks.append(("Delivered state has no unchecked gates", "PASS" if not unchecked else "FAIL", "; ".join(unchecked) if unchecked else "all checked"))
        latest_render_mtime = max((path.stat().st_mtime for path in (episode / "renders").glob("*.mp4")), default=0)
        if latest_render_mtime and state_path.stat().st_mtime < latest_render_mtime:
            warnings.append("PROJECT_STATE.md is older than the newest MP4 in renders/.")

    compliance_path = episode / "COMPLIANCE_CHECKLIST.md"
    publish_path = episode / "PUBLISH_PACKAGE.md"
    if not compliance_path.is_file():
        checks.append(("Compliance checklist authority", "FAIL", "COMPLIANCE_CHECKLIST.md missing"))
    else:
        duplicate_detail = False
        if publish_path.is_file():
            publish = publish_path.read_text(encoding="utf-8")
            duplicate_detail = bool(
                re.search(
                    r"^\s*-\s*\[[ xX]\]\s*(?:Platform AIGC declaration selected|Visible disclosure text|Capability claims scoped)",
                    publish,
                    flags=re.M,
                )
            )
        checks.append(
            (
                "Compliance checklist authority",
                "FAIL" if duplicate_detail else "PASS",
                "duplicate compliance checklist in PUBLISH_PACKAGE.md" if duplicate_detail else "COMPLIANCE_CHECKLIST.md is authoritative",
            )
        )

    failures = [name for name, status, _ in checks if status == "FAIL"]
    report = [
        "# Technical Verification",
        "",
        f"- Candidate: `{video}`",
        f"- Evidence: `{evidence}`",
        f"- Overall: {'FAIL' if failures else 'PASS'}",
        "",
        "## Hard gates",
        "",
        "| Check | Status | Evidence |",
        "|---|---|---|",
    ]
    report.extend(f"| {name} | {status} | {detail.replace('|', '/')} |" for name, status, detail in checks)
    report.extend(["", "## Silence and state warnings", ""])
    report.extend(f"- {warning}" for warning in warnings)
    report.extend(["", "## Files", "", "- `ffprobe.json`", "- `decode.log`", "- `silence.log`", "- `loudness.log`", "- `anchors-diff.md`", "- `contact-sheet.jpg`", "- `scene-boundaries/`", ""])
    (evidence / "TECHNICAL_VERIFICATION.md").write_text("\n".join(report), encoding="utf-8")
    if failures:
        print("FAIL: " + ", ".join(failures), file=sys.stderr)
        raise SystemExit(1)
    print("PASS: episode verification")


if __name__ == "__main__":
    main()
