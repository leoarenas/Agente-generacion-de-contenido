from __future__ import annotations

import argparse
import json
import mimetypes
import time
import unicodedata
import urllib.parse
import urllib.request
import urllib.error
import uuid
from pathlib import Path


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Publish a content-engine run through Upload-Post using explicit UTF-8 multipart fields."
    )
    parser.add_argument("--workspace", default=".", help="Repo root or workspace root.")
    parser.add_argument("--run", required=True, help="Run folder name inside content-engine-runtime/runs.")
    parser.add_argument(
        "--platform",
        choices=["linkedin", "instagram"],
        required=True,
        help="Single platform to publish.",
    )
    parser.add_argument("--poll-seconds", type=int, default=5, help="Seconds between async polls.")
    parser.add_argument("--max-polls", type=int, default=24, help="Maximum async polls.")
    return parser.parse_args()


def read_dotenv(path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        values[key.strip()] = value
    return values


def normalize_text(value: str) -> str:
    return unicodedata.normalize("NFC", value)


def build_multipart(fields: list[tuple[str, str]], files: list[tuple[str, Path]]) -> tuple[bytes, str]:
    boundary = f"----CodexUploadPost{uuid.uuid4().hex}"
    chunks: list[bytes] = []

    for name, value in fields:
        chunks.extend(
            [
                f"--{boundary}\r\n".encode("ascii"),
                f'Content-Disposition: form-data; name="{name}"\r\n'.encode("ascii"),
                b"Content-Type: text/plain; charset=UTF-8\r\n\r\n",
                normalize_text(value).encode("utf-8"),
                b"\r\n",
            ]
        )

    for name, path in files:
        mime_type = mimetypes.guess_type(path.name)[0] or "application/octet-stream"
        chunks.extend(
            [
                f"--{boundary}\r\n".encode("ascii"),
                (
                    f'Content-Disposition: form-data; name="{name}"; filename="{path.name}"\r\n'
                ).encode("utf-8"),
                f"Content-Type: {mime_type}\r\n\r\n".encode("ascii"),
                path.read_bytes(),
                b"\r\n",
            ]
        )

    chunks.append(f"--{boundary}--\r\n".encode("ascii"))
    return b"".join(chunks), f"multipart/form-data; boundary={boundary}"


def http_json(url: str, api_key: str, data: bytes | None = None, content_type: str | None = None) -> tuple[int, dict]:
    headers = {"Authorization": f"Apikey {api_key}"}
    if content_type:
        headers["Content-Type"] = content_type
    request = urllib.request.Request(url, data=data, headers=headers)
    try:
        with urllib.request.urlopen(request, timeout=120) as response:
            return response.status, json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        raw_body = exc.read().decode("utf-8", errors="replace")
        try:
            payload = json.loads(raw_body)
        except json.JSONDecodeError:
            payload = {"error": raw_body or exc.reason}
        return exc.code, payload


def extract_section(
    drafts_text: str,
    section_name: str,
    next_section_name: str | None = None,
) -> str:
    start = drafts_text.index(section_name)
    if next_section_name and next_section_name in drafts_text[start + len(section_name) :]:
        end = drafts_text.index(next_section_name, start + len(section_name))
        section = drafts_text[start:end]
    else:
        section = drafts_text[start:]
    lines = section.splitlines()[2:]
    return normalize_text("\n".join(lines).strip())


def choose_user(env: dict[str, str], platform: str) -> str:
    if platform == "linkedin":
        return env.get("UPLOAD_POST_LINKEDIN_PROFILE") or env.get("UPLOAD_POST_PROFILE", "")
    if platform == "instagram":
        return env.get("UPLOAD_POST_INSTAGRAM_PROFILE") or env.get("UPLOAD_POST_PROFILE", "")
    return env.get("UPLOAD_POST_PROFILE", "")


def main() -> int:
    args = parse_args()
    workspace_root = Path(args.workspace).resolve()
    run_dir = workspace_root / "content-engine-runtime" / "runs" / args.run
    env_path = workspace_root / "content-engine-runtime" / "config" / ".env"
    payload_path = run_dir / "publish-payload.json"
    drafts_path = run_dir / "drafts.md"

    env = read_dotenv(env_path)
    api_key = env.get("UPLOAD_POST_API_KEY")
    if not api_key:
        raise SystemExit("UPLOAD_POST_API_KEY missing in content-engine-runtime/config/.env")

    payload = json.loads(payload_path.read_text(encoding="utf-8"))
    drafts_text = drafts_path.read_text(encoding="utf-8")
    image_path = Path(payload["image_path"])
    if not image_path.exists():
        raise SystemExit(f"Image file not found: {image_path}")

    raw_title = payload.get("title", "") or payload.get("headline", "")
    if raw_title:
        title = normalize_text(raw_title)
    else:
        title = normalize_text("Publicacion")
    linkedin_caption = normalize_text(payload["caption"])
    instagram_caption = extract_section(drafts_text, "## Instagram", "## Facebook")
    user = choose_user(env, args.platform)
    if not user:
        raise SystemExit(f"Missing Upload-Post profile for {args.platform}")

    fields: list[tuple[str, str]] = [
        ("user", user),
        ("platform[]", args.platform),
        ("title", title),
        ("media_type", "IMAGE"),
        ("visibility", "PUBLIC"),
        ("async_upload", "true"),
        ("request_id", str(uuid.uuid4())),
    ]

    if args.platform == "linkedin":
        fields.append(("description", linkedin_caption))
        fields.append(("linkedin_title", title))
        fields.append(("linkedin_description", linkedin_caption))
        page_id = env.get("UPLOAD_POST_LINKEDIN_PAGE_ID", "").strip()
        if page_id:
            fields.append(("target_linkedin_page_id", page_id))
    else:
        fields.append(("description", instagram_caption))
        fields.append(("instagram_title", title))
        fields.append(("instagram_description", instagram_caption))

    body, content_type = build_multipart(fields, [("photos[]", image_path)])
    status_code, upload_json = http_json(
        "https://api.upload-post.com/api/upload_photos",
        api_key,
        data=body,
        content_type=content_type,
    )

    result: dict[str, object] = {
        "upload_status_code": status_code,
        "upload_response": upload_json,
    }

    request_id = upload_json.get("request_id")
    if request_id:
        status_url = (
            "https://api.upload-post.com/api/uploadposts/status?"
            + urllib.parse.urlencode({"request_id": request_id})
        )
        last_status: dict[str, object] | None = None
        for _ in range(args.max_polls):
            time.sleep(args.poll_seconds)
            poll_code, poll_json = http_json(status_url, api_key)
            last_status = {"status_code": poll_code, "response": poll_json}
            if poll_json.get("status") in {"completed", "failed"}:
                break
        result["final_status"] = last_status

    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
