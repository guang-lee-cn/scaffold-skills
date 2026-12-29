#!/usr/bin/env python3
"""进度 / 问题台账轮转：按天 + 按大小切割，旧记录进 archive/YYYY-MM-DD/。

用法：python3 quality/rotate_records.py --project <项目根> [--date YYYY-MM-DD]
              [--max-kb 20] [--keep 5] [--dry-run] [--selftest]

规则见 scaffold/policies/record-rotation.md：
  - 进度：保留当前批次、未关闭卡片与最新 keep 条已关闭卡片；旧条目归档。
  - 台账：closed/wontfix 补齐根因栏后当日归档；open/fixing/verifying 保留。
  - 活跃文件超过 max-kb 时继续从可归档条目中按最旧优先切割；仍超限退出 2，不静默截断。
"""
import argparse
import datetime
import os
import re
import shutil
import sys
import tempfile

DEFAULT_MAX_KB = 20
DEFAULT_KEEP = 5
KEEP_CLOSED_BATCHES = 1
TERMINAL_CARD = {"closed", "wontfix"}
TERMINAL_ISSUE = {"closed", "wontfix"}
ACTIVE_DIR = os.path.join("workflow", "delivery")
ARCHIVE_DIR = os.path.join(ACTIVE_DIR, "archive")


def split_cells(line):
    s = line.strip()
    if s.startswith("|"):
        s = s[1:]
    if s.endswith("|"):
        s = s[:-1]
    return [c.strip() for c in s.split("|")]


def is_separator(line):
    return bool(re.fullmatch(r"\s*\|?[\s:\-|]+\|?\s*", line)) and "-" in line and "|" in line


def clean_status(cell):
    return cell.strip().strip("`*").strip().lower()


def col_index(header, names, default):
    cells = split_cells(header)
    for i, cell in enumerate(cells):
        for name in names:
            if name in cell:
                return i
    return default


def get_section(lines, keyword):
    start = None
    for i, line in enumerate(lines):
        if line.startswith("## ") and keyword in line:
            start = i
            break
    if start is None:
        return None
    end = len(lines)
    for j in range(start + 1, len(lines)):
        if lines[j].startswith("## "):
            end = j
            break
    return start, end


def find_table(lines, start, end):
    i = start
    while i < end:
        if lines[i].lstrip().startswith("|") and i + 1 < end and is_separator(lines[i + 1]):
            j = i + 2
            rows = []
            while j < end and lines[j].lstrip().startswith("|"):
                rows.append(j)
                j += 1
            return {
                "header": lines[i],
                "sep": lines[i + 1],
                "rows": rows,
            }
        i += 1
    return None


def nonempty(cell):
    return cell.strip().strip("`*").strip() not in ("", "-", "—", "–")


def add_index(text, new_entries):
    if not new_entries:
        return text
    lines = text.splitlines(keepends=True)
    sec = get_section(lines, "归档索引")
    heading = "## 归档索引\n"
    note = "> 活跃区只保留当前窗口；归档不可变，按日期/序号查找。\n"
    existing = []
    if sec:
        start, end = sec
        existing = [l for l in lines[start + 1:end] if l.lstrip().startswith("- ")]
        lines = lines[:start] + lines[end:]
    # 新归档放最前；保留既有索引，去重
    merged = []
    for line in new_entries + existing:
        if line not in merged:
            merged.append(line)
    block = [heading, "\n", note, "\n"] + [l if l.endswith("\n") else l + "\n" for l in merged]
    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    if lines:
        lines.append("\n")
    lines.extend(block)
    return "".join(lines)


def make_archive(kind, date, nn, trigger, source_rel, active_name, sections):
    out = [
        f"# {kind}归档 — {date} / {nn:02d}\n\n",
        f"> 来源：`{source_rel}`；切割日期：{date}\n",
        f"> 触发：{trigger}\n",
        f"> 活跃文件：[../../{active_name}](../../{active_name})\n",
    ]
    for title, header, sep, rows in sections:
        if not rows:
            continue
        out += [f"\n## {title}\n\n", header if header.endswith("\n") else header + "\n",
                sep if sep.endswith("\n") else sep + "\n"]
        for row in rows:
            out.append(row if row.endswith("\n") else row + "\n")
    return "".join(out)


def next_archive_nn(archive_root, date, kind):
    day_dir = os.path.join(archive_root, date)
    if not os.path.isdir(day_dir):
        return 1
    mx = 0
    pat = re.compile(rf"^{re.escape(kind)}-(\d+)\.md$")
    for name in os.listdir(day_dir):
        m = pat.match(name)
        if m:
            mx = max(mx, int(m.group(1)))
    return mx + 1


def plan_progress(lines, date, max_bytes, keep, nn):
    """返回 (new_lines, archive_sections_or_None, archive_rel, overflow, trigger, warnings)"""
    removed = set()
    warnings = []
    warnings_overflow = []

    def get_table(section_keyword):
        sec = get_section(lines, section_keyword)
        if not sec:
            return None
        table = find_table(lines, sec[0] + 1, sec[1])
        if not table:
            return None
        table["section"] = section_keyword
        return table

    batch_t = get_table("批次")
    card_t = get_table("卡片")
    batch_meta = card_meta = None
    if batch_t:
        st_i = col_index(batch_t["header"], ["状态"], 3)
        batch_meta = {"table": batch_t, "st_i": st_i, "closed": []}
        for pos, idx in enumerate(batch_t["rows"]):
            cells = split_cells(lines[idx])
            if st_i < len(cells) and clean_status(cells[st_i]) == "已关闭":
                batch_meta["closed"].append(pos)
        keep_batch = set(batch_meta["closed"][-KEEP_CLOSED_BATCHES:]) if KEEP_CLOSED_BATCHES else set()
        for pos in batch_meta["closed"]:
            if pos not in keep_batch:
                removed.add(batch_t["rows"][pos])
    if card_t:
        st_i = col_index(card_t["header"], ["状态"], 3)
        id_i = col_index(card_t["header"], ["卡号"], 0)
        card_meta = {"table": card_t, "st_i": st_i, "id_i": id_i, "terminal": []}
        for pos, idx in enumerate(card_t["rows"]):
            cells = split_cells(lines[idx])
            if st_i < len(cells) and clean_status(cells[st_i]) in TERMINAL_CARD:
                card_meta["terminal"].append(pos)
        keep_cards = set(card_meta["terminal"][-keep:]) if keep else set()
        for pos in card_meta["terminal"]:
            if pos not in keep_cards:
                removed.add(card_t["rows"][pos])

    # 大小切割候选：当前窗口里仍保留的已终止卡片（最旧优先），其次已关闭批次
    candidates = []
    if card_meta:
        for pos in card_meta["terminal"]:
            idx = card_meta["table"]["rows"][pos]
            if idx not in removed:
                candidates.append(idx)
    if batch_meta:
        for pos in batch_meta["closed"]:
            idx = batch_meta["table"]["rows"][pos]
            if idx not in removed:
                candidates.append(idx)

    original_size = sum(len(l.encode("utf-8")) for l in lines)
    size_trim = original_size > max_bytes
    archive_rel = f"archive/{date}/进度-{nn:02d}.md"
    bullet = f"- [{date}/进度-{nn:02d}.md]({archive_rel})\n"

    def build_active():
        return "".join(l for i, l in enumerate(lines) if i not in removed)

    overflow = False
    while True:
        active = build_active()
        if removed:
            active = add_index(active, [bullet])
        if len(active.encode("utf-8")) <= max_bytes:
            break
        if not candidates:
            overflow = True
            break
        idx = candidates.pop(0)
        if idx in removed:
            continue
        removed.add(idx)
        size_trim = True

    new_lines = active.splitlines(keepends=True)
    sections = []
    for name, meta in (("批次", batch_meta), ("卡片", card_meta)):
        if not meta:
            continue
        table = meta["table"]
        rows = [lines[idx] for idx in table["rows"] if idx in removed]
        sections.append((name, table["header"], table["sep"], rows))
    if not removed:
        return lines, None, None, False, "日切/窗口", warnings
    trigger = "大小 > %dKB" % (max_bytes // 1024) if size_trim else "日切/窗口"
    if overflow:
        warnings.append("进度.md 去除可归档条目后仍超过 %dKB；请人工拆分或关闭条目" % (max_bytes // 1024))
    return new_lines, sections, archive_rel, overflow, trigger, warnings


def plan_ledger(lines, date, max_bytes, nn):
    removed = set()
    warnings = []
    archived_ids = set()

    def get_table(keyword):
        sec = get_section(lines, keyword)
        if not sec:
            return None
        table = find_table(lines, sec[0] + 1, sec[1])
        if not table:
            return None
        table["section"] = keyword
        return table

    rec_t = get_table("记录字段")
    root_t = get_table("根因栏")
    rec_meta = root_meta = None
    root_complete = {}
    if root_t:
        id_i = col_index(root_t["header"], ["编号"], 0)
        rc_i = col_index(root_t["header"], ["根因"], 1)
        cat_i = col_index(root_t["header"], ["根因类别"], 2)
        gate_i = col_index(root_t["header"], ["本可被哪道门禁发现"], 3)
        ctr_i = col_index(root_t["header"], ["反例检验"], 4)
        root_meta = {"table": root_t, "id_i": id_i}
        for idx in root_t["rows"]:
            cells = split_cells(lines[idx])
            if id_i >= len(cells):
                continue
            rid = cells[id_i].strip().strip("`*")
            ok = all(i < len(cells) and nonempty(cells[i]) for i in (id_i, rc_i, cat_i, gate_i, ctr_i))
            root_complete[rid] = ok

    if rec_t:
        id_i = col_index(rec_t["header"], ["编号"], 0)
        st_i = col_index(rec_t["header"], ["状态"], 6)
        rec_meta = {"table": rec_t, "id_i": id_i, "st_i": st_i}
        for idx in rec_t["rows"]:
            cells = split_cells(lines[idx])
            if id_i >= len(cells) or st_i >= len(cells):
                continue
            rid = cells[id_i].strip().strip("`*")
            status = clean_status(cells[st_i])
            if status not in TERMINAL_ISSUE:
                continue
            if root_complete.get(rid, False):
                removed.add(idx)
                archived_ids.add(rid)
            else:
                warnings.append("问题台账 %s 状态 %s 但根因栏未补齐（根因/类别/门禁/反例），保留活跃区" % (rid, status))

    root_rows_archived = []
    if root_t:
        id_i = root_meta["id_i"]
        for idx in root_t["rows"]:
            cells = split_cells(lines[idx])
            if id_i < len(cells) and cells[id_i].strip().strip("`*") in archived_ids:
                removed.add(idx)
                root_rows_archived.append(lines[idx])

    archive_rel = f"archive/{date}/问题台账-{nn:02d}.md"
    bullet = f"- [{date}/问题台账-{nn:02d}.md]({archive_rel})\n"
    active = "".join(l for i, l in enumerate(lines) if i not in removed)
    if removed:
        active = add_index(active, [bullet])
    overflow = len(active.encode("utf-8")) > max_bytes
    if overflow:
        warnings.append("问题台账.md 活跃未终止项超过 %dKB，无法继续切割；请关闭/拆分条目或提高上限" % (max_bytes // 1024))

    sections = []
    if rec_t:
        rows = [lines[idx] for idx in rec_t["rows"] if idx in removed]
        sections.append(("记录字段", rec_t["header"], rec_t["sep"], rows))
    if root_t:
        rows = [lines[idx] for idx in root_t["rows"] if idx in removed]
        sections.append(("根因栏", root_t["header"], root_t["sep"], rows))
    if not removed:
        return lines, None, None, overflow, "日切/复盘", warnings
    trigger = "大小 > %dKB" % (max_bytes // 1024) if len("".join(lines).encode("utf-8")) > max_bytes else "日切/复盘"
    return active.splitlines(keepends=True), sections, archive_rel, overflow, trigger, warnings


def rotate_project(project, date, max_kb, keep, dry_run=False):
    base = os.path.join(project, ACTIVE_DIR)
    prog_path = os.path.join(base, "进度.md")
    led_path = os.path.join(base, "问题台账.md")
    if not os.path.isfile(prog_path) or not os.path.isfile(led_path):
        print("[错误] 缺 workflow/delivery/进度.md 或 问题台账.md", file=sys.stderr)
        return 1
    max_bytes = max_kb * 1024
    archive_root = os.path.join(project, ARCHIVE_DIR)
    p_nn = next_archive_nn(archive_root, date, "进度")
    l_nn = next_archive_nn(archive_root, date, "问题台账")

    prog_text = open(prog_path, encoding="utf-8").read()
    led_text = open(led_path, encoding="utf-8").read()
    p_new, p_sec, p_rel, p_over, p_trig, p_warn = plan_progress(
        prog_text.splitlines(keepends=True), date, max_bytes, keep, p_nn)
    l_new, l_sec, l_rel, l_over, l_trig, l_warn = plan_ledger(
        led_text.splitlines(keepends=True), date, max_bytes, l_nn)
    for w in p_warn + l_warn:
        print("[警告] " + w, file=sys.stderr)

    if dry_run:
        print("[预览] 进度归档=%s 台账归档=%s 进度NN=%02d 台账NN=%02d" % (
            bool(p_sec and any(r for _, _, _, r in p_sec)),
            bool(l_sec and any(r for _, _, _, r in l_sec)), p_nn, l_nn))
        return 2 if (p_over or l_over) else 0

    day_dir = os.path.join(archive_root, date)
    wrote_any = False
    if p_sec and any(rows for _, _, _, rows in p_sec):
        os.makedirs(day_dir, exist_ok=True)
        path = os.path.join(day_dir, f"进度-{p_nn:02d}.md")
        while os.path.exists(path):
            p_nn += 1
            path = os.path.join(day_dir, f"进度-{p_nn:02d}.md")
        p_new, p_sec, p_rel, p_over, p_trig, _ = plan_progress(
            prog_text.splitlines(keepends=True), date, max_bytes, keep, p_nn)
        open(path, "x", encoding="utf-8").write(
            make_archive("进度", date, p_nn, p_trig, "workflow/delivery/进度.md", "进度.md", p_sec))
        open(prog_path, "w", encoding="utf-8").write("".join(p_new))
        print(f"[归档] workflow/delivery/archive/{date}/进度-{p_nn:02d}.md（进度）")
        wrote_any = True
    if l_sec and any(rows for _, _, _, rows in l_sec):
        os.makedirs(day_dir, exist_ok=True)
        path = os.path.join(day_dir, f"问题台账-{l_nn:02d}.md")
        while os.path.exists(path):
            l_nn += 1
            path = os.path.join(day_dir, f"问题台账-{l_nn:02d}.md")
        l_new, l_sec, l_rel, l_over, l_trig, _ = plan_ledger(
            led_text.splitlines(keepends=True), date, max_bytes, l_nn)
        open(path, "x", encoding="utf-8").write(
            make_archive("问题台账", date, l_nn, l_trig, "workflow/delivery/问题台账.md", "问题台账.md", l_sec))
        open(led_path, "w", encoding="utf-8").write("".join(l_new))
        print(f"[归档] workflow/delivery/archive/{date}/问题台账-{l_nn:02d}.md（问题台账）")
        wrote_any = True
    if not wrote_any:
        print("[跳过] 无可归档条目")
    return 2 if (p_over or l_over) else 0


def selftest():
    tmp = tempfile.mkdtemp(prefix="rotate-records-")
    try:
        base = os.path.join(tmp, ACTIVE_DIR)
        os.makedirs(base)
        prog = (
            "# 进度 —— 自测\n\n## 批次\n\n| 批次 | 范围 | 开始 | 状态 | 复盘 |\n|---|---|---|---|---|\n"
            "| B0 | 更旧 | 2026-12-19 | 已关闭 | r0.md |\n| B1 | 旧 | 2026-12-20 | 已关闭 | r1.md |\n| B2 | 当前 | 2026-12-25 | 进行中 | — |\n\n"
            "## 卡片\n\n| 卡号 | 里程碑 | 目标（一句话） | 状态 | 证据 | 更新 |\n|---|---|---|---|---|---|\n"
            "| C1 | M1 | old | closed | c1 | 2026-12-20 |\n"
            "| C2 | M1 | old | closed | c2 | 2026-12-21 |\n"
            "| C3 | M1 | old | closed | c3 | 2026-12-22 |\n"
            "| C4 | M1 | open | open | — | 2026-12-25 |\n\n"
            "## 下一步\n\n- C4\n"
        )
        led = (
            "# 问题台账 —— 自测\n\n## 记录字段\n\n"
            "| 编号 | 现象 | 证据定位 | 定级 | 影响面 | 分类 | 状态 | 负责人 | 修复卡 | 验证方式 | 根因类别 | 本可被哪道门禁发现 | 关闭时间 | 备注 |\n"
            "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|\n"
            "| I1 | old | x | P2 | x | 实现缺陷 | closed | a | — | t | 实现缺陷 | tsan | 2026-12-24 | — |\n"
            "| I2 | open | x | P2 | x | 实现缺陷 | open | a | — | t | — | — | — | — |\n\n"
            "## 根因栏\n\n| 编号 | 根因 | 根因类别 | 本可被哪道门禁发现 | 反例检验 | 同类是否还有 |\n|---|---|---|---|---|---|\n"
            "| I1 | root | 实现缺陷 | tsan | 无 | 无 |\n"
        )
        open(os.path.join(base, "进度.md"), "w", encoding="utf-8").write(prog)
        open(os.path.join(base, "问题台账.md"), "w", encoding="utf-8").write(led)

        # dry-run 不改文件
        before = open(os.path.join(base, "进度.md"), encoding="utf-8").read()
        rc = rotate_project(tmp, "2026-12-25", 20, 2, dry_run=True)
        assert rc == 0 and open(os.path.join(base, "进度.md"), encoding="utf-8").read() == before

        rc = rotate_project(tmp, "2026-12-25", 20, 2)
        assert rc == 0, rc
        day = os.path.join(base, "archive", "2026-12-25")
        p_arch = os.path.join(day, "进度-01.md")
        l_arch = os.path.join(day, "问题台账-01.md")
        assert os.path.isfile(p_arch) and os.path.isfile(l_arch)
        p_txt = open(p_arch, encoding="utf-8").read()
        l_txt = open(l_arch, encoding="utf-8").read()
        assert "| C1 |" in p_txt and "| B0 |" in p_txt
        assert "| C2 |" not in p_txt and "| B1 |" not in p_txt
        assert "| I1 |" in l_txt and "| I2 |" not in l_txt
        assert "| I1 | root |" in l_txt
        p_act = open(os.path.join(base, "进度.md"), encoding="utf-8").read()
        l_act = open(os.path.join(base, "问题台账.md"), encoding="utf-8").read()
        assert "| C4 |" in p_act and "| B2 |" in p_act and "| C1 |" not in p_act
        assert "| C2 |" in p_act and "| C3 |" in p_act and "| B1 |" in p_act
        assert "| I2 |" in l_act and "| I1 |" not in l_act
        assert "archive/2026-12-25/进度-01.md" in p_act
        assert "archive/2026-12-25/问题台账-01.md" in l_act

        # 同一窗口再跑不重复归档
        rc = rotate_project(tmp, "2026-12-25", 20, 2)
        assert rc == 0
        assert not os.path.exists(os.path.join(day, "进度-02.md"))

        # 大小切：1KB 上限下最旧的已关闭卡片会被移出，活跃文件降到上限内，未关闭卡保留
        sroot = os.path.join(tmp, "size")
        sbase = os.path.join(sroot, ACTIVE_DIR)
        os.makedirs(sbase)
        cards = "".join("| C%02d | M1 | this is an old closed card row | closed | c | 2026-12-20 |\n" % i
                        for i in range(1, 21))
        p2 = ("# 进度\n\n## 卡片\n\n| 卡号 | 里程碑 | 目标（一句话） | 状态 | 证据 | 更新 |\n"
              "|---|---|---|---|---|---|\n" + cards +
              "| C99 | M1 | open current | open | — | 2026-12-25 |\n\n## 下一步\n\n- C99\n")
        open(os.path.join(sbase, "进度.md"), "w", encoding="utf-8").write(p2)
        open(os.path.join(sbase, "问题台账.md"), "w", encoding="utf-8").write(
            "# 问题台账\n\n## 记录字段\n\n| 编号 | 状态 |\n|---|---|\n| I2 | open |\n")
        rc = rotate_project(sroot, "2026-12-25", 1, 5)
        assert rc == 0, rc
        p2_act = open(os.path.join(sbase, "进度.md"), encoding="utf-8").read()
        assert len(p2_act.encode("utf-8")) <= 1024
        assert "| C99 |" in p2_act and "| C01 |" not in p2_act
        assert os.path.isfile(os.path.join(sbase, "archive", "2026-12-25", "进度-01.md"))
        print("[自检通过] rotate_records：日切/窗口、大小切、复盘归档、同号、dry-run 均逐项通过")
        return 0
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser(description="进度/问题台账按天+按大小轮转")
    ap.add_argument("--project", default=".")
    ap.add_argument("--date", default=datetime.date.today().isoformat())
    ap.add_argument("--max-kb", type=int, default=DEFAULT_MAX_KB)
    ap.add_argument("--keep", type=int, default=DEFAULT_KEEP)
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest()
    try:
        datetime.date.fromisoformat(args.date)
    except ValueError:
        print("[错误] --date 需要 YYYY-MM-DD", file=sys.stderr)
        return 1
    if args.max_kb <= 0 or args.keep < 0:
        print("[错误] --max-kb 必须 > 0，--keep 必须 >= 0", file=sys.stderr)
        return 1
    project = os.path.abspath(args.project)
    return rotate_project(project, args.date, args.max_kb, args.keep, args.dry_run)


if __name__ == "__main__":
    sys.exit(main())