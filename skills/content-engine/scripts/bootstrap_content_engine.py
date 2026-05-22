from __future__ import annotations

import argparse
import shutil
from pathlib import Path


TEMPLATE_FILES = {
    "assets/templates/brand-brief.yaml": "content-engine-runtime/briefs/brand-brief.yaml",
    "assets/templates/content-request.md": "content-engine-runtime/templates/content-request.md",
    "assets/templates/publish-payload.json": "content-engine-runtime/publish/publish-request.json",
}

RUNTIME_DIRS = [
    "content-engine-runtime/briefs",
    "content-engine-runtime/config",
    "content-engine-runtime/inputs",
    "content-engine-runtime/templates",
    "content-engine-runtime/runs",
    "content-engine-runtime/images",
    "content-engine-runtime/publish",
]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Bootstrap the repo-local runtime folders for the content-engine skill."
    )
    parser.add_argument(
        "--workspace",
        default=".",
        help="Repo root or workspace root where the runtime folders should be created.",
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="Overwrite seeded template files if they already exist.",
    )
    return parser.parse_args()


def write_env_example(runtime_root: Path, force: bool) -> Path:
    env_path = runtime_root / "config" / ".env.example"
    content = "\n".join(
        [
            "# Local runtime secrets for content-engine",
            "# Copy this file to .env and fill only the values you need.",
            "",
            "FAL_KEY=",
            "UPLOAD_POST_API_KEY=",
            "UPLOAD_POST_PROFILE=",
            "UPLOAD_POST_INSTAGRAM_PROFILE=",
            "UPLOAD_POST_LINKEDIN_PROFILE=",
            "UPLOAD_POST_LINKEDIN_PAGE_ID=",
            "GROQ_API_KEY=",
            "",
        ]
    )
    if force or not env_path.exists():
        env_path.write_text(content, encoding="utf-8")
    return env_path


def write_env_file(runtime_root: Path, force: bool) -> Path:
    env_path = runtime_root / "config" / ".env"
    content = "\n".join(
        [
            "# Local runtime secrets for content-engine",
            "# This file is ignored by git.",
            "",
            "FAL_KEY=",
            "UPLOAD_POST_API_KEY=",
            "UPLOAD_POST_PROFILE=",
            "UPLOAD_POST_INSTAGRAM_PROFILE=",
            "UPLOAD_POST_LINKEDIN_PROFILE=",
            "UPLOAD_POST_LINKEDIN_PAGE_ID=",
            "GROQ_API_KEY=",
            "",
        ]
    )
    if force or not env_path.exists():
        env_path.write_text(content, encoding="utf-8")
    return env_path


def copy_templates(skill_root: Path, workspace_root: Path, force: bool) -> list[Path]:
    created: list[Path] = []
    for source_rel, dest_rel in TEMPLATE_FILES.items():
        source = skill_root / source_rel
        destination = workspace_root / dest_rel
        destination.parent.mkdir(parents=True, exist_ok=True)
        if force or not destination.exists():
            shutil.copyfile(source, destination)
            created.append(destination)
    return created


def main() -> int:
    args = parse_args()
    workspace_root = Path(args.workspace).resolve()
    skill_root = Path(__file__).resolve().parent.parent

    for relative_dir in RUNTIME_DIRS:
        (workspace_root / relative_dir).mkdir(parents=True, exist_ok=True)

    runtime_root = workspace_root / "content-engine-runtime"
    env_path = write_env_example(runtime_root, args.force)
    local_env_path = write_env_file(runtime_root, args.force)
    seeded_files = copy_templates(skill_root, workspace_root, args.force)

    print("Content Engine runtime ready:")
    print(f"- workspace: {workspace_root}")
    print(f"- runtime:   {runtime_root}")
    print(f"- env file:  {env_path}")
    print(f"- local env: {local_env_path}")
    if seeded_files:
        print("- seeded templates:")
        for path in seeded_files:
            print(f"  - {path}")
    else:
        print("- seeded templates: none (all already existed)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
