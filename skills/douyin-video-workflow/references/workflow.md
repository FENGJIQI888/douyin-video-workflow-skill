# Narrated Short-Video Workflow

## Contents

1. Project modes
2. Production stages
3. Recut boundaries
4. Completion gates

## Project modes

- `new`: create a project from a manuscript, link, or source package.
- `continue`: resume the first incomplete stage recorded in `PROJECT_STATE.md`.
- `recut`: return to the smallest stage affected by feedback.
- `publish`: assemble final video, cover, copy, disclosures, and verification.
- `cleanup`: inventory candidates and request approval before deletion.

## Production stages

Before stage 0, run `scripts/check-environment.sh`. If it reports a missing dependency, stop and ask the user whether to install it. Do not install without approval and do not generate a downgraded video.

### 0. Brief

Lock the audience, single main subject, promise, aspect ratio, duration, and deliverables. Create `PROJECT_BRIEF.md` and `PROJECT_STATE.md`.

### 1. Sources and facts

Separate facts, opinions, and methods. Verify changing claims with current primary sources. Record access restrictions and attribution in `SOURCE_AND_FACTS.md`.

### 2. Script

Use hook, problem, mechanism, example or method, conclusion, and call to action. Make the subject explicit early. Write `SCRIPT.md`.

### 3. Narration

Prefer one continuous narration generation for one speaker. If chunking is unavoidable, hold voice, model, speed, and performance settings constant, then listen across every join.

### 4. Audio clock

Record narration start, end, keyword timestamps, caption timing, and scene boundaries. Do not lock motion before narration is accepted.

### 5. Materials

Prioritize user material, official evidence, real workflow artifacts, reliable public material, generated illustration, then authored graphics. Record every choice in `MATERIAL_TO_SCRIPT_MAP.md`.

### 6. Storyboard and edit

Build the editable narration, captions, sound design, and export timeline in ChatCut. Build typography, diagrams, process animation, and keyword-timed motion in HyperFrames. Give each scene a spoken purpose. Keep titles, evidence, explanation, and captions in separate safe zones. Explain foreign-language interfaces in the audience's language.

For every list or process, begin with an empty container. Reveal each item on its corresponding spoken keyword with a deliberate HyperFrames entrance and a ChatCut sound-effect cue. Keep the spoken keyword, motion entrance, and SFX hit aligned within 3 frames. Never reveal later items early.

### 7. Risk preview

Preview the opening, dense lists, complex processes, scene boundaries, and previously reported problem areas before rendering the full video.

### 8. Sound and render

Use sound effects to clarify every required item entrance, transition, warning, and completion event. Keep narration intelligible. Confirm that every `SFX_PLAN.md` cue exists in both the ChatCut timeline and final mix. Save new material versions instead of overwriting accepted files. Do not use static PNG slides joined with FFmpeg, Python/Pillow presentation frames, or simple zoompan as the primary video implementation.

### 9. Compliance and technical checks

Label AI-generated or AI-narrated content accurately where required. Check layout, captions, contrast, encoding, decode integrity, silence, loudness, audio continuity, and the final frame. Record the ChatCut project, HyperFrames composition, keyword timing table, and SFX evidence.

### 10. Publish package

Deliver the final video, finished cover, final title and copy, requested topics, disclosures, and verification evidence.

## Recut boundaries

- Copy or cover feedback: change only the publish package.
- Sound feedback: change sound design and mix.
- Material or motion feedback: preserve accepted script and narration when possible.
- Narration wording or speed: rebuild timing-dependent scenes, captions, and sound cues.
- Factual or narrative error: return to sources or script.

## Completion gates

- Artifact existence is not enough; update `PROJECT_STATE.md` with evidence.
- A final video must contain readable video and audio streams and pass full decode.
- A final video must have an editable ChatCut timeline and HyperFrames composition or rendered motion-layer source.
- Every list item must have a spoken-keyword timestamp, motion timestamp, SFX timestamp, and measured error within 3 frames.
- Every planned sound effect must be audible in the final mix and traceable to the ChatCut timeline.
- Static-slide, presentation-style, or simple zoompan output cannot pass the visual-production gate.
- A publish handoff is incomplete if any explicitly requested video, copy, cover, or evidence item is missing.
- Final acceptance is not deletion authorization.
