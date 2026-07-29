#!/usr/bin/env python3
"""Build keyword_anchors.json from marked narration and word timestamps."""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import math
import os
import re
import sys
import unicodedata
from pathlib import Path


ROLE_MAP = {
    "hook": "hook",
    "problem": "problem",
    "mechanism": "mechanism",
    "method": "method",
    "example": "method",
    "conclusion": "conclusion",
    "cta": "cta",
}


def fail(message: str) -> None:
    print(f"ERROR: {message}", file=sys.stderr)
    raise SystemExit(2)


def normalized(text: str) -> str:
    return "".join(
        ch.casefold()
        for ch in unicodedata.normalize("NFKC", text)
        if not ch.isspace() and not unicodedata.category(ch).startswith(("P", "S"))
    )


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def find_word_list(payload: object) -> tuple[list[dict], str]:
    if isinstance(payload, list):
        return payload, "seconds"
    if not isinstance(payload, dict):
        fail("word timestamp JSON must be an object or array")
    unit = str(payload.get("time_unit", "seconds")).lower()
    for key in ("words", "tokens", "items"):
        value = payload.get(key)
        if isinstance(value, list):
            return value, unit
    transcript = payload.get("transcript")
    if isinstance(transcript, dict):
        for key in ("words", "tokens", "items"):
            value = transcript.get(key)
            if isinstance(value, list):
                return value, unit
    segments = payload.get("segments")
    if isinstance(segments, list):
        flattened: list[dict] = []
        for segment in segments:
            if isinstance(segment, dict):
                value = segment.get("words") or segment.get("tokens")
                if isinstance(value, list):
                    flattened.extend(value)
        if flattened:
            return flattened, unit
    fail("no words/tokens/items list found in timestamp JSON")


def time_seconds(item: dict, prefix: str, unit: str, fps: int) -> float:
    explicit = (
        (f"{prefix}_s", 1.0),
        (f"{prefix}_ms", 0.001),
        (f"{prefix}_frame", 1.0 / fps),
        (f"{prefix}Frame", 1.0 / fps),
    )
    for key, multiplier in explicit:
        if key in item:
            return float(item[key]) * multiplier
    aliases = (prefix, f"{prefix}_time", f"{prefix}Time")
    for key in aliases:
        if key in item:
            value = float(item[key])
            if unit in ("milliseconds", "millisecond", "ms"):
                return value / 1000.0
            if unit in ("frames", "frame"):
                return value / fps
            return value
    fail(f"timestamp item lacks {prefix} time: {item!r}")


def parse_words(payload: object, fps: int) -> list[dict]:
    raw_words, unit = find_word_list(payload)
    words: list[dict] = []
    for raw in raw_words:
        if not isinstance(raw, dict):
            continue
        text = raw.get("word", raw.get("text", raw.get("token", raw.get("content", ""))))
        if not isinstance(text, str) or not normalized(text):
            continue
        start = time_seconds(raw, "start", unit, fps)
        has_end = any(
            key in raw
            for key in ("end_s", "end_ms", "end_frame", "endFrame", "end", "end_time", "endTime")
        )
        if has_end:
            end = time_seconds(raw, "end", unit, fps)
        else:
            end = start
        if start < 0 or end < start:
            fail(f"invalid word timestamp: {raw!r}")
        words.append({"text": text, "norm": normalized(text), "start": start, "end": end})
    if not words:
        fail("timestamp JSON contains no usable words")
    if any(words[index]["start"] > words[index + 1]["start"] for index in range(len(words) - 1)):
        fail("word timestamps are not sorted")
    return words


def parse_markers(script: str) -> tuple[list[dict], list[dict]]:
    role = "method"
    markers: list[dict] = []
    segments: list[dict] = []
    paragraph: list[str] = []

    def flush() -> None:
        nonlocal paragraph
        if not paragraph:
            return
        text = " ".join(line.strip() for line in paragraph).strip()
        found = list(re.finditer(r"『([^』]+)』", text))
        if found:
            segment_id = f"S{len(segments) + 1:02d}"
            segments.append(
                {
                    "id": segment_id,
                    "role": role,
                    "text": re.sub(r"[『』]", "", text),
                }
            )
        for match in found:
            keyword = match.group(1).strip()
            if keyword:
                markers.append(
                    {
                        "keyword": keyword,
                        "segment": segment_id,
                    }
                )
        paragraph = []

    for line in script.splitlines():
        heading = re.match(r"^#{1,6}\s+(.+?)\s*$", line)
        if heading:
            flush()
            lower = normalized(heading.group(1))
            matched = next((value for key, value in ROLE_MAP.items() if key in lower), None)
            if matched:
                role = matched
            continue
        if not line.strip():
            flush()
        elif not line.lstrip().startswith((">", "|", "```")):
            paragraph.append(line)
    flush()
    if not markers:
        fail("SCRIPT.md contains no 『keyword』 markers")
    return markers, segments


def build_stream(words: list[dict]) -> tuple[str, list[int]]:
    chars: list[str] = []
    owners: list[int] = []
    for index, word in enumerate(words):
        for char in word["norm"]:
            chars.append(char)
            owners.append(index)
    return "".join(chars), owners


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--script", required=True)
    parser.add_argument("--words", required=True)
    parser.add_argument("--audio", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--episode")
    parser.add_argument("--fps", type=int, default=30)
    parser.add_argument("--voice", default="unspecified")
    parser.add_argument("--speed-ratio", type=float, default=1.0)
    parser.add_argument("--duration", type=float, required=True)
    parser.add_argument("--locked-at")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    script_path = Path(args.script)
    words_path = Path(args.words)
    audio_path = Path(args.audio)
    output_path = Path(args.output)
    for path in (script_path, words_path, audio_path):
        if not path.is_file():
            fail(f"missing input: {path}")
    if args.fps <= 0 or args.duration <= 0 or args.speed_ratio <= 0:
        fail("fps, duration, and speed ratio must be positive")

    markers, segment_defs = parse_markers(script_path.read_text(encoding="utf-8"))
    words = parse_words(json.loads(words_path.read_text(encoding="utf-8")), args.fps)
    stream, owners = build_stream(words)
    cursor = 0
    anchors: list[dict] = []
    unmatched: list[str] = []
    for index, marker in enumerate(markers, start=1):
        needle = normalized(marker["keyword"])
        position = stream.find(needle, cursor)
        if position < 0:
            unmatched.append(marker["keyword"])
            continue
        first_word = owners[position]
        last_word = owners[position + len(needle) - 1]
        frame = int(round(words[first_word]["start"] * args.fps))
        anchor_id = f"A{index:02d}"
        anchors.append(
            {
                "id": anchor_id,
                "keyword": marker["keyword"],
                "segment": marker["segment"],
                "frame": frame,
                "triggers": [
                    {
                        "type": "motion",
                        "target": f"MG-{anchor_id}",
                        "action": "enter",
                    },
                    {
                        "type": "sfx",
                        "cue": "library:select-in-chatcut",
                        "gain_db": -16,
                    },
                ],
            }
        )
        cursor = position + len(needle)
    if unmatched:
        fail("keywords not found in word timestamps, in order: " + ", ".join(unmatched))

    total_frames = int(round(args.duration * args.fps))
    segments: list[dict] = []
    segment_cursor = 0
    for index, segment in enumerate(segment_defs):
        segment_text = normalized(segment["text"])
        position = stream.find(segment_text, segment_cursor)
        if position >= 0:
            first_word = owners[position]
            last_word = owners[position + len(segment_text) - 1]
            start_frame = int(round(words[first_word]["start"] * args.fps))
            end_frame = max(
                start_frame,
                int(math.ceil(words[last_word]["end"] * args.fps)) - 1,
            )
            segment_cursor = position + len(segment_text)
        else:
            member_frames = [
                anchor["frame"] for anchor in anchors if anchor["segment"] == segment["id"]
            ]
            start_frame = 0 if index == 0 else min(member_frames)
            next_member_frames = [
                anchor["frame"]
                for anchor in anchors
                if index + 1 < len(segment_defs)
                and anchor["segment"] == segment_defs[index + 1]["id"]
            ]
            end_frame = (
                min(next_member_frames) - 1 if next_member_frames else total_frames - 1
            )
        segments.append(
            {
                **segment,
                "start_frame": start_frame,
                "end_frame": max(start_frame, min(end_frame, total_frames - 1)),
            }
        )

    locked_at = args.locked_at
    if not locked_at:
        modified = dt.datetime.fromtimestamp(audio_path.stat().st_mtime, tz=dt.timezone.utc)
        locked_at = modified.astimezone().isoformat(timespec="seconds")
    payload = {
        "version": 1,
        "episode": args.episode or script_path.parent.name,
        "fps": args.fps,
        "audio": {
            "file": os.path.relpath(audio_path, output_path.parent),
            "sha256": sha256(audio_path),
            "duration_s": round(args.duration, 6),
            "total_frames": total_frames,
            "voice": args.voice,
            "speed_ratio": args.speed_ratio,
            "locked_at": locked_at,
        },
        "segments": segments,
        "anchors": anchors,
    }
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"WROTE: {output_path}")
    print(f"ANCHORS: {len(anchors)}")


if __name__ == "__main__":
    main()
