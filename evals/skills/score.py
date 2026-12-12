#!/usr/bin/env python3
"""对技能输出跑机械 rubric。

用法：
    python3 evals/skills/score.py --scenario scenarios/router-01.md --message candidates/model/router-01.md

不调用模型；候选由人或模型生成。机械分只管覆盖与禁区，语义质量仍需独立复核。
退出码：0 通过；1 不通过；2 用法错误；3 评分器内部错误。
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path


def parse_frontmatter(path: Path) -> dict:
    text = path.read_text(encoding="utf-8")
    if not text.startswith("---"):
        return {}
    end = text.find("\n---", 3)
    if end == -1:
        return {}
    meta: dict[str, object] = {}
    key = ""
    for line in text[3:end].splitlines():
        if re.match(r"^\s*-\s+", line) and key:
            meta.setdefault(key, []).append(line.split("-", 1)[1].strip())
            continue
        if ":" in line:
            key, value = line.split(":", 1)
            key = key.strip()
            value = value.strip()
            meta[key] = value if value else []
    return meta


def as_list(value: object) -> list[str]:
    if isinstance(value, list):
        return [str(v).strip().strip('"\'') for v in value]
    if value is None or value == "":
        return []
    return [str(value).strip().strip('"\'')]


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--scenario", required=True)
    parser.add_argument("--message", required=True)
    parser.add_argument("--model", default="")
    args = parser.parse_args()

    scenario = Path(args.scenario)
    message_path = Path(args.message)
    if not scenario.is_file() or not message_path.is_file():
        print("scenario 或 message 不存在", file=sys.stderr)
        return 2

    meta = parse_frontmatter(scenario)
    text = message_path.read_text(encoding="utf-8")
    reasons: list[str] = []

    must = as_list(meta.get("must"))
    should = as_list(meta.get("should"))
    forbid = as_list(meta.get("forbid"))
    min_should = int(meta.get("min_should", len(should) or 0))

    for token in must:
        if token not in text:
            reasons.append(f"缺必答: {token}")
    hit = [token for token in should if token in text]
    if len(hit) < min_should:
        missing = [token for token in should if token not in text]
        reasons.append(f"覆盖不足: 命中 {len(hit)}/{len(should)}，缺 {', '.join(missing)}")
    for token in forbid:
        if token in text:
            reasons.append(f"命中禁区: {token}")

    model = f" model={args.model}" if args.model else ""
    if reasons:
        print(f"FAIL {scenario.stem}{model}: " + "; ".join(reasons))
        return 1
    print(f"PASS {scenario.stem}{model}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # 评分器崩溃必须是独立退出码，不能伪装成候选 FAIL
        print(f"score.py 内部错误: {exc}", file=sys.stderr)
        raise SystemExit(3)
