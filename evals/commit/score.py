#!/usr/bin/env python3
"""对一个 commit message 候选跑 lint + 机械 rubric。

用法：
    python3 -I score.py --scenario scenarios/01-feat-restart.md \
        --message candidates/model-a/01-feat-restart.txt [--model model-a]

退出码：0 通过；1 不通过；2 用法错误；3 评分器内部错误。
不判断“人能不能读懂”——那一步靠四问人工/独立模型复核。
"""
import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parent.parent
LINT = REPO / "scaffold" / "quality" / "commit-lint.sh"

GENERIC_RE = re.compile(
    r"(fix bug|update code|update the code|修复.*问题|修改代码|优化代码|调整代码|变更代码|改一下|修复一下)",
    re.I,
)
TYPE_SCOPE_RE = re.compile(r"^([A-Za-z]+)\(([^)]+)\):\s+\S")
CODE_ID_RE = re.compile(r"\b[A-Za-z_][A-Za-z0-9_]*::|\b[A-Za-z_][A-Za-z0-9_]*\(\)")
BARE_METRIC_RE = re.compile(r"\d+(\.\d+)?%|行覆盖|门禁[^\n]*绿")
BOUNDARY_RE = re.compile(r"(Scope[:：]|不做|不在本提交|范围外|不覆盖|未做|行为不变|无行为变化|不影响|不变)")
EVIDENCE_RE = re.compile(r"(Run[:：]|用例|测试|回归|验证|复现)")


def parse_scenario(path: Path) -> dict:
    text = path.read_text(encoding="utf-8")
    meta = {}
    if not text.startswith("---"):
        return meta
    end = text.find("\n---", 3)
    if end == -1:
        return meta
    for line in text[3:end].splitlines():
        if ":" in line:
            key, value = line.split(":", 1)
            meta[key.strip()] = value.strip()
    return meta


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

    meta = parse_scenario(scenario)
    message = message_path.read_text(encoding="utf-8")
    lines = message.splitlines()
    subject = lines[0] if lines else ""
    reasons = []

    env = os.environ.copy()
    env["COMMIT_LINT_NO_CONF"] = "1"
    env["SCOPES"] = meta.get("scope", "")
    lint = subprocess.run(
        ["bash", str(LINT), str(message_path)],
        capture_output=True,
        text=True,
        env=env,
    )
    if lint.returncode != 0:
        reasons.append("lint 未通过")

    match = TYPE_SCOPE_RE.match(subject)
    if not match:
        reasons.append("标题不是 type(scope): ...")
    else:
        if meta.get("type") and match.group(1) != meta["type"]:
            reasons.append(f"type 应为 {meta['type']}")
        if meta.get("scope") and match.group(2) != meta["scope"]:
            reasons.append(f"scope 应为 {meta['scope']}")

    if GENERIC_RE.search(subject):
        reasons.append("标题太泛")

    required = [x.strip() for x in meta.get("required", "").split(",") if x.strip()]
    missing = [term for term in required if term.lower() not in message.lower()]
    if missing:
        reasons.append("缺必需词: " + ",".join(missing))

    if meta.get("boundary", "false").lower() == "true" and not BOUNDARY_RE.search(message):
        reasons.append("缺边界")
    if meta.get("evidence", "false").lower() == "true" and not EVIDENCE_RE.search(message):
        reasons.append("缺证据")
    if CODE_ID_RE.search(message):
        reasons.append("含代码标识")
    if BARE_METRIC_RE.search(message) and not re.search(r"^Run[:：]", message, re.M):
        reasons.append("含裸指标")

    model = args.model or message_path.parent.name
    if reasons:
        print(f"FAIL {scenario.stem} model={model}: " + "; ".join(reasons))
        if lint.returncode != 0 and lint.stderr.strip():
            print("  lint: " + lint.stderr.strip().splitlines()[0])
        return 1
    print(f"PASS {scenario.stem} model={model}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exc:  # 评分器崩溃必须是独立退出码，不能伪装成候选 FAIL
        print(f"score.py 内部错误: {exc}", file=sys.stderr)
        sys.exit(3)
