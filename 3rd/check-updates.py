#!/usr/bin/env python3
"""第三方技能库查新 / catalog 校验。

用法：
    python3 3rd/check-updates.py --offline   # 只校验 catalog.json（CI 用）
    python3 3rd/check-updates.py             # 联网查 GitHub release / 最新 commit

联网查新只打印报告，不修改 catalog；确认后手工更新 pinned / latest_seen / last_checked。
"""
from __future__ import annotations

import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent
CATALOG = ROOT / "catalog.json"
STATUSES = {"track", "selective", "stale", "reference-only", "rejected"}
REQUIRED = ("name", "repo", "kind", "license", "pinned", "last_checked", "status", "use")


def load_catalog() -> dict:
    try:
        return json.loads(CATALOG.read_text(encoding="utf-8"))
    except FileNotFoundError:
        print(f"[错误] 缺 {CATALOG}", file=sys.stderr)
        raise SystemExit(2)
    except json.JSONDecodeError as exc:
        print(f"[错误] catalog.json 解析失败：{exc}", file=sys.stderr)
        raise SystemExit(2)


def validate(data: dict) -> list[str]:
    errs: list[str] = []
    entries = data.get("entries")
    if not isinstance(entries, list) or not entries:
        return ["entries 必须是非空数组"]
    names = set()
    for i, entry in enumerate(entries, 1):
        if not isinstance(entry, dict):
            errs.append(f"entries[{i}] 不是对象")
            continue
        for key in REQUIRED:
            if not entry.get(key):
                errs.append(f"{entry.get('name', f'entries[{i}]')}: 缺 {key}")
        status = entry.get("status")
        if status and status not in STATUSES:
            errs.append(f"{entry.get('name', f'entries[{i}]')}: 未知 status {status}")
        name = entry.get("name")
        if name in names:
            errs.append(f"重复 name: {name}")
        names.add(name)
    return errs


def gh_get(url: str) -> dict | None:
    req = urllib.request.Request(
        url,
        headers={
            "Accept": "application/vnd.github+json",
            "User-Agent": "scaffold-skills-3rd-check",
        },
    )
    token = os.environ.get("GITHUB_TOKEN")
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    try:
        with urllib.request.urlopen(req, timeout=12) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as exc:
        print(f"  [warn] {url}: {exc}")
        return None


def version_tuple(value: str) -> tuple[int, ...]:
    return tuple(int(n) for n in re.findall(r"\d+", value))


def online_report(data: dict) -> int:
    drift = 0
    for entry in data.get("entries", []):
        name = entry.get("name", "?")
        repo = entry.get("repo")
        pinned = entry.get("pinned", "")
        status = entry.get("status", "")
        print(f"\n== {name} ({repo}, pinned={pinned}, status={status})")
        if not repo or status == "reference-only" or pinned == "removed":
            print("  [skip] 只作参考/已移除")
            continue
        release = gh_get(f"https://api.github.com/repos/{repo}/releases/latest")
        commit = gh_get(f"https://api.github.com/repos/{repo}/commits?per_page=1")
        latest_tag = (release or {}).get("tag_name", "")
        latest_commit = ""
        latest_date = ""
        if isinstance(commit, list) and commit:
            commit = commit[0]
        if isinstance(commit, dict):
            latest_commit = commit.get("sha", "")[:8]
            latest_date = commit.get("commit", {}).get("author", {}).get("date", "")
        print(f"  latest_release={latest_tag or '-'} latest_commit={latest_commit or '-'} {latest_date}")
        if latest_tag and pinned and latest_tag != pinned:
            if version_tuple(latest_tag) > version_tuple(pinned):
                print(f"  [DRIFT] pinned={pinned} / latest={latest_tag}")
                drift += 1
            else:
                print(f"  [info] release tag {latest_tag} 不新于 pinned={pinned}")
        elif not latest_tag:
            print("  [info] 无 GitHub release；按 commit/上游 plugin 版本手工比对")
    return drift


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--offline", action="store_true", help="只校验 catalog.json")
    parser.add_argument("--fail-on-drift", action="store_true", help="发现 release 漂移时 exit 1")
    args = parser.parse_args()

    data = load_catalog()
    errs = validate(data)
    for err in errs:
        print(f"[错误] {err}", file=sys.stderr)
    if errs:
        return 1
    if args.offline:
        print(f"[ok] 第三方目录：{len(data['entries'])} 条")
        return 0
    drift = online_report(data)
    if drift and args.fail_on_drift:
        return 1
    print(f"\n[完成] {len(data['entries'])} 条；漂移 {drift} 条")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
