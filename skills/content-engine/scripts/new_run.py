from __future__ import annotations

import argparse
import json
import re
from datetime import datetime
from pathlib import Path


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Create a timestamped run folder for a new content-engine execution."
    )
    parser.add_argument(
        "--workspace",
        default=".",
        help="Repo root or workspace root that contains content-engine-runtime.",
    )
    parser.add_argument(
        "--slug",
        default="content-run",
        help="Short label for this run folder.",
    )
    return parser.parse_args()


def slugify(value: str) -> str:
    cleaned = re.sub(r"[^a-zA-Z0-9]+", "-", value.strip().lower()).strip("-")
    return cleaned or "content-run"


def write_if_missing(path: Path, content: str) -> None:
    if not path.exists():
        path.write_text(content, encoding="utf-8")


def main() -> int:
    args = parse_args()
    workspace_root = Path(args.workspace).resolve()
    runtime_root = workspace_root / "content-engine-runtime"
    runs_root = runtime_root / "runs"
    runs_root.mkdir(parents=True, exist_ok=True)

    timestamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    run_name = f"{timestamp}-{slugify(args.slug)}"
    run_dir = runs_root / run_name
    run_dir.mkdir(parents=True, exist_ok=False)

    write_if_missing(
        run_dir / "source.md",
        "# Source\n\n- Describe the input or paste the normalized source here.\n",
    )
    write_if_missing(
        run_dir / "angles.md",
        "# Angles\n\n- Capture 2-3 candidate angles here before drafting.\n- Note whether each angle is best as a real story, strong opinion, framework, or soft-sell piece.\n- Prefer consequence-led angles over abstract process explanation.\n",
    )
    write_if_missing(
        run_dir / "drafts.md",
        "# Drafts\n\n## LinkedIn\n\n## X\n\n## Instagram\n\n## YouTube Shorts\n\n## TikTok\n",
    )
    write_if_missing(
        run_dir / "review.md",
        "# Review\n\n- Final chosen angle:\n- Story or lived-experience anchor:\n- Human consequence highlighted:\n- Visual concept:\n- Visual format: editorial plate / framework / checklist / diagram / simple carousel\n- CTA type: opinion / memory / experience / commercial\n- Publish readiness:\n- Risks:\n- Avoid: synthetic people, futuristic UI, overloaded layout, generic AI look, top-left author headers or signature strips\n",
    )
    publish_payload = {
        "profile": "",
        "channels": [],
        "caption": "",
        "image_path": "",
        "image_prompt": "",
        "cta": "",
        "status": "draft",
        "notes": "",
    }
    write_if_missing(
        run_dir / "publish-payload.json",
        json.dumps(publish_payload, indent=2, ensure_ascii=False) + "\n",
    )

    print(f"Created run folder: {run_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
