---
name: douyin-video-workflow
description: Produce Chinese narrated short videos with a strict ChatCut timeline, HyperFrames keyword-timed motion, synchronized item-by-item sound effects, and technical evidence. Use for new video production, continuing an unfinished project, targeted recuts, sound design, final verification, publish-package preparation, or safe cleanup planning for Douyin and similar short-video platforms.
---

# Douyin Video Workflow

Build short videos around a spoken-audio master clock and enforce one production standard. Never downgrade to a simpler rendering method.

## Start

1. Run `bash scripts/check-environment.sh` before creating project artifacts.
2. If the check reports missing plugins, skills, or tools, stop. Ask the user whether to install them. Do not install without approval. Do not create a fallback render.
3. Read [references/workflow.md](references/workflow.md).
4. For an existing project, read `PROJECT_STATE.md` before changing anything.
5. Detect the requested mode: `new`, `continue`, `recut`, `publish`, or `cleanup`.
6. For `new`, run:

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

- ChatCut is mandatory for the editable timeline, narration, captions, sound design, and final export.
- HyperFrames is mandatory for typography, diagrams, process animation, and keyword-timed motion layers.
- Use FFmpeg only for final mixing support and technical evidence; it is not the primary motion-design tool.
- Static PNG slides joined with FFmpeg are prohibited as the primary video implementation.
- Do not substitute Python or Pillow slides, presentation-style stills, or simple zoompan effects for ChatCut and HyperFrames.
- If ChatCut or HyperFrames is unavailable, stop and ask the user whether to install the missing plugin or Skill. Do not create a fallback render.

## Synchronization contract

For every list or multi-step process:

1. Start with the list container empty.
2. Reveal each item only when its corresponding spoken keyword begins.
3. Give every item a deliberate HyperFrames entrance animation.
4. Place one synchronized sound-effect cue on every item entrance in ChatCut.
5. Keep motion and sound synchronization within 3 frames of the spoken keyword.
6. Never display all items before they are spoken.

## Verification

Run the bundled verifier on every final candidate:

```bash
bash scripts/verify-video.sh final.mp4 verify
```

Require readable video and audio streams, a full decode pass, recorded silence and loudness diagnostics, a ChatCut editable-project reference, a HyperFrames composition reference, keyword timing evidence, and SFX evidence. Review the generated report; diagnostics are evidence, not automatic editorial approval.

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

Do not mark a video complete if the primary visual track is static slides, a list appears before its spoken cue, a planned sound effect is absent from the final mix, the ChatCut timeline is missing, the HyperFrames composition is missing, or keyword timing evidence is missing. Do not claim completion until every required artifact and check is recorded in `PROJECT_STATE.md`.
