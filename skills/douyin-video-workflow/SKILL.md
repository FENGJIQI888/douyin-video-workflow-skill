---
name: douyin-video-workflow
description: Turn a manuscript, link, source package, or existing cut into a structured and technically verified Chinese narrated short-video project. Use for new video production, resuming an unfinished project, targeted recuts, narration-led timing, material mapping, sound design, technical verification, publish-package preparation, or safe cleanup planning for Douyin and similar short-video platforms.
---

# Douyin Video Workflow

Build short videos around a spoken-audio master clock and preserve evidence for every completed stage.

## Start

1. Read [references/workflow.md](references/workflow.md).
2. For an existing project, read `PROJECT_STATE.md` before changing anything.
3. Detect the requested mode: `new`, `continue`, `recut`, `publish`, or `cleanup`.
4. For `new`, run:

```bash
bash scripts/new-video-project.sh --title "<title>" --root "<project-root>" --ratio 9:16 --duration 60
```

## Execution contract

- Treat final narration as the timing authority. Retiming narration requires retiming scenes, captions, motion, and sound effects.
- Record inaccessible, paywalled, or login-only sources. Never invent unavailable content.
- Map every factual or illustrative asset to current narration in `MATERIAL_TO_SCRIPT_MAP.md`.
- Distinguish official evidence, user material, public material, generated illustration, and authored graphics.
- Create a new version for material changes. Never overwrite an accepted render.
- Prepare a cleanup list first. Delete only after explicit authorization.
- Treat publishing, external sends, credentials, and account operations as separate authorized actions.

## Tool selection

- Use any editable timeline tool available to the user for narration, captions, and manual adjustments.
- Use a motion-graphics or code-based renderer for precise keyword-timed typography.
- Use FFmpeg and the bundled verification script for final technical evidence.
- Keep provider-specific steps optional. Do not assume access to a particular TTS, editing, or image-generation service.

## Verification

Run the bundled verifier on every final candidate:

```bash
bash scripts/verify-video.sh final.mp4 verify
```

Require readable video and audio streams, a full decode pass, and recorded silence and loudness diagnostics. Review the generated report; diagnostics are evidence, not automatic editorial approval.

## Publish package

Prepare:

1. Final MP4.
2. One final title and ready-to-post copy.
3. A finished 3:4 cover image.
4. Platform disclosures and current topics when requested.
5. Verification evidence.

Copy a confirmed final video without overwriting prior deliveries:

```bash
bash scripts/publish-video.sh --input final.mp4 --title "<title>" --output-dir "<delivery-directory>"
```

Do not claim completion until the requested artifacts exist and the corresponding checks are recorded in `PROJECT_STATE.md`.
