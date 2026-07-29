#!/usr/bin/env python3
"""Compare anchor frames with a normalized ChatCut timeline export."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path


def fail(message: str) -> None:
    print(f"ERROR: {message}", file=sys.stderr)
    raise SystemExit(2)


def frame_of(event: dict, fps: int) -> int:
    for key in ("frame", "start_frame", "startFrame"):
        if key in event:
            return int(round(float(event[key])))
    for key in ("start_s", "start", "start_time", "startTime"):
        if key in event:
            return int(round(float(event[key]) * fps))
    fail(f"timeline event lacks frame/start time: {event!r}")


def event_lists(payload: dict) -> dict[str, list[dict]]:
    result = {
        "motion": list(payload.get("motion_events", payload.get("motion", [])) or []),
        "sfx": list(payload.get("sfx_cues", payload.get("sfx", [])) or []),
    }
    for event in payload.get("events", []) or []:
        if isinstance(event, dict) and event.get("type") in result:
            result[event["type"]].append(event)
    return result


def audio_hash(payload: dict) -> str:
    direct = payload.get("audio_sha256")
    if isinstance(direct, str):
        return direct
    audio = payload.get("audio")
    if isinstance(audio, dict) and isinstance(audio.get("sha256"), str):
        return audio["sha256"]
    return ""


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("anchors")
    parser.add_argument("timeline")
    parser.add_argument("--output")
    parser.add_argument("--tolerance", type=int, default=3)
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    if args.tolerance < 0:
        fail("tolerance must be non-negative")
    anchors_path = Path(args.anchors)
    timeline_path = Path(args.timeline)
    for path in (anchors_path, timeline_path):
        if not path.is_file():
            fail(f"missing input: {path}")
    anchors_payload = json.loads(anchors_path.read_text(encoding="utf-8"))
    timeline_payload = json.loads(timeline_path.read_text(encoding="utf-8"))
    fps = int(anchors_payload.get("fps", 30))
    events = event_lists(timeline_payload)
    failures: list[str] = []
    planned_hash = str(anchors_payload.get("audio", {}).get("sha256", ""))
    actual_hash = audio_hash(timeline_payload)
    if not planned_hash or not actual_hash:
        failures.append("audio SHA-256 missing from anchors or timeline export")
    elif planned_hash != actual_hash:
        failures.append("timeline audio SHA-256 does not match locked narration")

    rows: list[tuple[str, str, str, int, str, str]] = []
    for anchor in anchors_payload.get("anchors", []):
        anchor_id = str(anchor.get("id", ""))
        planned = int(anchor.get("frame", -1))
        for trigger in anchor.get("triggers", []):
            trigger_type = trigger.get("type")
            if trigger_type not in events:
                failures.append(f"{anchor_id}: unsupported trigger type {trigger_type!r}")
                continue
            candidates = [
                event
                for event in events[trigger_type]
                if event.get("anchor_id", event.get("anchorId")) == anchor_id
            ]
            if trigger_type == "motion" and not candidates:
                target = trigger.get("target")
                candidates = [event for event in events[trigger_type] if event.get("target") == target]
            if not candidates:
                failures.append(f"{anchor_id}: missing {trigger_type} event")
                rows.append((anchor_id, str(anchor.get("keyword", "")), trigger_type, planned, "—", "FAIL"))
                continue
            actual = frame_of(candidates[0], fps)
            difference = abs(actual - planned)
            status = "PASS" if difference <= args.tolerance else "FAIL"
            if status == "FAIL":
                failures.append(
                    f"{anchor_id}: {trigger_type} differs by {difference} frames (limit {args.tolerance})"
                )
            if trigger_type == "sfx" and not candidates[0].get("cue"):
                failures.append(f"{anchor_id}: SFX cue name is empty")
                status = "FAIL"
            rows.append(
                (
                    anchor_id,
                    str(anchor.get("keyword", "")),
                    trigger_type,
                    planned,
                    str(actual),
                    f"{difference} / {status}",
                )
            )

    report = [
        "# Anchor Diff",
        "",
        f"- Anchors: `{anchors_path}`",
        f"- Timeline export: `{timeline_path}`",
        f"- Tolerance: ±{args.tolerance} frames",
        f"- Audio lock: {'PASS' if planned_hash and planned_hash == actual_hash else 'FAIL'}",
        "",
        "| Anchor | Keyword | Trigger | Planned frame | Actual frame | Diff / Status |",
        "|---|---|---|---:|---:|---|",
    ]
    report.extend(
        f"| {anchor_id} | {keyword} | {kind} | {planned} | {actual} | {status} |"
        for anchor_id, keyword, kind, planned, actual, status in rows
    )
    report.extend(["", "## Result", ""])
    if failures:
        report.append("FAIL")
        report.extend(f"- {item}" for item in failures)
    else:
        report.append("PASS")
    rendered = "\n".join(report) + "\n"
    if args.output:
        output_path = Path(args.output)
        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_path.write_text(rendered, encoding="utf-8")
        print(f"WROTE: {output_path}")
    else:
        print(rendered, end="")
    if failures:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
