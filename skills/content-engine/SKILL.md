---
name: content-engine
description: Generate, refine, and operationalize social-media content systems inside a Codex workspace using a reusable brand brief, structured source intake, multi-channel drafting, visual direction, human approval, and optional publication handoff. Use when Codex needs to turn ideas, URLs, PDFs, audio, video, or notes into ready-to-review content assets or build the repo workflow that supports that process.
---

# Content Engine

## Overview

Use this skill to build or run a repeatable content pipeline inside the current repo. The pipeline assumes:

- a reusable brand brief
- source material that can arrive as text, URL, PDF, audio, or video
- channel-specific output
- a human approval checkpoint before any live publish step

Use the bundled scripts first when the workspace has not been prepared yet.

## Quick Start

If the repo does not yet contain the content-engine runtime folders, run:

```powershell
python skills/content-engine/scripts/bootstrap_content_engine.py --workspace .
```

If the user is starting a fresh piece of content, create a new run folder:

```powershell
python skills/content-engine/scripts/new_run.py --workspace .
```

This creates repo-local folders and templates under `content-engine-runtime/`.

## Workflow

### 1. Prepare the workspace

- Run `bootstrap_content_engine.py` once per repo.
- Keep secrets out of git. Use `content-engine-runtime/config/.env.example` as the schema and `content-engine-runtime/config/.env` for live local values.
- Store the reusable brand brief at `content-engine-runtime/briefs/brand-brief.yaml`.

For Upload-Post publishing, keep these values in `content-engine-runtime/config/.env`:

- `UPLOAD_POST_API_KEY`
- `UPLOAD_POST_PROFILE`
- `UPLOAD_POST_INSTAGRAM_PROFILE` optional when Instagram uses a different profile
- `UPLOAD_POST_LINKEDIN_PROFILE` optional when LinkedIn uses a different profile
- `UPLOAD_POST_LINKEDIN_PAGE_ID` optional when publishing to a LinkedIn company page

When publishing through Upload-Post, read local text assets as UTF-8 and send post fields with explicit UTF-8 multipart encoding so accents, ñ, and other symbols are preserved end to end.

If the brief is missing, create or refine it from the template in `assets/templates/brand-brief.yaml`.

### 2. Normalize the source

- Create a run folder with `new_run.py`.
- Put the working source into the run's `source.md`.
- If the source is a URL, summarize it before drafting.
- If the source is audio or video, transcribe it first, then summarize the transcript.
- If the source is a PDF, extract the core arguments, data points, and quotes before proposing angles.

Use concise notes. Preserve the raw insight, not every sentence.

### 3. Propose angles before drafting

Always propose 2-3 angles before writing channel outputs unless the user explicitly asked for direct drafting.

Each angle should state:

- the core claim
- who it is for
- why it is timely or useful
- what tone it invites

When possible, balance future ideas with this mix:

- 40% real stories or observed cases
- 30% strong opinions or uncomfortable truths
- 20% frameworks, methods, or step lists
- 10% soft-sell content

Save the chosen angle in the run's `angles.md`.

### 4. Draft per channel

Generate channel-specific drafts only after the angle is chosen. Default channels:

- LinkedIn
- X
- Instagram
- YouTube Shorts
- TikTok

Respect the brand brief first, then the channel. Do not let channel conventions erase the brand voice.

When drafting:

- keep one clear idea per piece
- preserve any anti-topics from the brief
- include a concrete CTA only if the brief calls for one
- make platform differences explicit instead of lightly rewording the same paragraph five times
- default to writing as a person with lived or observed experience, not as a detached consultant voice
- speak first about the human or business consequence, then the technical explanation
- prefer short paragraphs and visible air over dense explanation
- create visible rhythm on the page through short lines, controlled pauses, and stronger transitions between ideas
- if the source supports it, use first person, observed cases, or brief stories to earn authority
- favor controlled polarization and uncomfortable truths over safe consensus phrasing
- aim for one or two memorable anchor lines per piece that can stand alone, be recalled easily, and feel worth sharing
- avoid defaulting to private-message or WhatsApp CTAs unless the user explicitly wants a conversion-first post

For LinkedIn specifically, default to:

- problem -> story -> learning -> solution
- opinionated hooks that interrupt scrolling
- consequence-led framing such as stress, retrabajo, dependence on one person, lost clients, weekend work, or messy growth
- CTAs that invite public comments through memories, disagreement, or lived experience instead of abstract yes-no questions
- when a CTA is phrased as a question to the audience, refer to "tu empresa" or "tu operacion" instead of generic wording like "una PyME" unless the user explicitly asks for a broader impersonal phrasing

Save working output in the run's `drafts.md`.

Read `references/channel-playbook.md` if you need reminders on how to differentiate the channels.

### 5. Plan the visual

Before generating an image, explain the visual concept in one line.

For LinkedIn, default to an executive editorial plate instead of an illustrative AI scene.
Prefer one clear business idea per piece, strong hierarchy, generous white space, and simple structures such as frameworks, checklists, before/after comparisons, arrows, blocks, or mini diagrams.
Avoid generic AI telltales such as synthetic people, unreal offices, glossy 3D renders, overloaded infographics, futuristic interfaces, or decorative elements that do not improve comprehension.
If a piece can communicate the idea with typography, layout, iconography, and clean shapes, prefer that route over a complex generated scene.
For carousels, default to the lighter variant: fewer elements, fewer blocks, less iconography, less text per slide, and one main idea per image.
For LinkedIn and Instagram feed assets, default to 1080x1350 4:5 unless the user explicitly asks for another ratio.
For LinkedIn carousels, default to a PDF handoff with vertically designed slides, ideally 7 to 12 pages, visible progress numbering, strong mobile legibility, and roughly 30 to 50 words maximum per slide.
Use safe margins and keep text away from the edges. If a slide would not read clearly on a phone in a quick scroll, simplify it.
Do not add a top-left author header, signature strip, or brand nameplate by default. Resolve brand presence through palette, typography, tone, and composition. Keep only the content itself and, if helpful, a subtle page number.

If the piece needs a brand logo, use only a user-provided logo asset or an explicitly stored brand asset from the workspace.
Do not invent, redraw, approximate, or substitute logos.
If no approved logo asset is available, stop and ask the user to provide one.

Choose one route:

- native image generation in the current Codex session
- external generation via Fal
- prompt-only handoff when the user wants to generate elsewhere

If the user wants real publication but the visual step is not ready, stop at review and ask for approval or missing assets.

Record the decision in `review.md`.

### 6. Review before publish

Never assume live publish is safe by default.

Show:

- final caption per destination channel
- selected image or image plan
- destination profile
- CTA
- any unresolved risk

Use the template fields in `publish/publish-request.json` when a publish handoff is needed.

Read `references/publish-handoff.md` when preparing a live or manual publishing step.

### 7. Publish or stop cleanly

If the environment is not wired for live publish, stop at a clean handoff:

- completed captions
- approved visual
- publish payload
- any manual next step

If live publish is wired, treat it as the final step after explicit confirmation.

## Repo Conventions

- Keep generated runtime artifacts under `content-engine-runtime/`.
- Keep reusable instructions inside this skill folder.
- Keep secrets untracked.
- Prefer updating existing brief and run files rather than scattering notes across the repo.

## Resources

### scripts

- `scripts/bootstrap_content_engine.py`: create the runtime folder structure and seed templates
- `scripts/new_run.py`: create a timestamped run directory with working files

### references

- `references/channel-playbook.md`: fast heuristics for distinguishing channel outputs
- `references/publish-handoff.md`: approval and handoff rules for publish-ready output

### assets

- `assets/templates/brand-brief.yaml`: reusable brand-brief starter
- `assets/templates/content-request.md`: source intake template
- `assets/templates/publish-payload.json`: publish handoff template
