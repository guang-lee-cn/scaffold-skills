#!/usr/bin/env python3
"""技能库自检 / catalog 生成。

用法：
    python3 scaffold/skill-lint.py           # 只检查，有错退出 1
    python3 scaffold/skill-lint.py --write   # 重新生成 skills/router/catalog.json
    python3 scaffold/skill-lint.py --project <项目根>  # 项目侧：router→skills.conf、卡.md 必装技能名

检查项：
    1. frontmatter：--- 包裹，含 name / description，description 单行且含「触发词：」；
       description 含步骤序列词（先…再… / 然后 / 第一步 / 接下来）→ 警告——疑似流程摘要，
       只写何时用（skill-writing-principles.md §3；裸 → 不告，iso 阶段命名链即误伤样本）
    2. catalog ↔ 目录一致：每个含 SKILL.md 的目录都在 catalog 里，反之亦然
    3. 相对链接可解析（skills/、scaffold/、docs/ 与根 README 一起查）
    4. 内容完全相同的重复文件（警告）
    5. 零引用的 scaffold 资产：policies / templates / sop / agents / skills（警告——熵的度量，SOP §11 第 4 项的删除候选）
    6. 触发词冲突（警告——两个技能抢同一个触发词，路由会靠猜）
    7. router §1 覆盖率 + 默认清单覆盖（错误——§1 是唯一手写路由表；catalog 有而 §1 无行 =
       索引缺项；§1 引用而默认 skills.conf.tpl [common] 未登记 = 新项目路由后装不上）
    8. 节级 TOC 一致性（错误——带 <!-- toc --> 标记的规范，TOC 条目数必须等于 ## 节数；
       漂移=锚点失效=「只读命中节」不可执行）
    9. 项目侧（--project）：router §1 引用未登记 → 警告；卡.md 必装技能名不可解析 → 错误
    10. skills/README.md 技能表 ↔ catalog 路径一致（错误——人类索引不能长成第二数据源）

不做的事：不校验措辞、不校验技能内容质量——那些靠评审。
"""
import hashlib
import json
import os
import re
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKILLS = os.path.join(REPO, "skills")
SCAFFOLD = os.path.join(REPO, "scaffold")
DOCS = os.path.join(REPO, "docs")
CATALOG = os.path.join(SKILLS, "router", "catalog.json")
# _cache 是 fetch.sh 下载的第三方全文，按设计不入库；它的相对链接不该影响仓库自检
SKIP_DIRS = {".git", "node_modules", "vendor", "_cache"}

# 步骤序列词：命中即疑似流程摘要（裸 → 不算——阶段命名链是合法用法）
SEQ_RE = re.compile(r"先.{0,20}再|然后|第一步|接下来")


def walk(root):
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS)
        for f in sorted(filenames):
            yield os.path.join(dirpath, f)


def parse_frontmatter(path):
    with open(path, encoding="utf-8") as fh:
        lines = fh.read().splitlines()
    if not lines or lines[0].strip() != "---":
        return None
    fm = {}
    last_key = None
    folded = False
    for line in lines[1:]:
        if line.strip() == "---":
            return fm
        m = re.match(r"^([A-Za-z_][\w-]*):\s*(.*)$", line)
        if m:
            last_key = m.group(1)
            value = m.group(2).strip()
            folded = value in (">", "|", ">-", "|-")
            # 引号标量：剥掉包裹引号，否则收尾引号会漏进 catalog 触发词
            if not folded and len(value) >= 2 and value[0] == value[-1] and value[0] in ('"', "'"):
                value = value[1:-1].strip()
            fm[last_key] = "" if folded else value
        elif last_key and line.strip():
            # 续行：多行标量；折叠块（>）按空格展平成一行
            fm[last_key] = f"{fm[last_key]} {line.strip()}".strip()
    return None


def skill_dirs():
    out = []
    for path in walk(SKILLS):
        if os.path.basename(path) == "SKILL.md":
            out.append(os.path.dirname(path))
    return out


def rel(path):
    """skills/ 下相对 skills/，其它相对仓库根——否则 scaffold 里的文件打印成 ../scaffold/x"""
    base = SKILLS if path == SKILLS or path.startswith(SKILLS + os.sep) else REPO
    return os.path.relpath(path, base).replace(os.sep, "/")


def entry_for(dir_path):
    fm = parse_frontmatter(os.path.join(dir_path, "SKILL.md")) or {}
    name = fm.get("name") or os.path.basename(dir_path)
    desc = fm.get("description", "")
    parts = re.split(r"触发词：|触发：|Trigger phrases[:：]", desc, maxsplit=1)
    body = parts[0]
    trig = parts[1].rstrip("。. ") if len(parts) > 1 else ""
    entry = {
        "name": name,
        "路径": rel(dir_path),
        "职责": body.strip().rstrip("。"),
        "触发词": trig,
    }
    return entry


def build_catalog():
    entries = sorted((entry_for(d) for d in skill_dirs()), key=lambda e: e["name"])
    return {
        "version": "0.3",
        "说明": "L0 Router 数据源，由 scaffold/skill-lint.py --write 生成，不要手改。"
                "本表与 skills/ 下所有含 SKILL.md 的目录一一对应；未登记 = 未启用。",
        "catalog": entries,
    }


def check_frontmatter():
    """返回 (errors, warnings)。

    硬错只有一类：frontmatter 缺失 / 缺 name / 缺 description——这会让技能装不上。
    其余（触发词、长度）只影响路由命中率，算警告，不拦。
    """
    errs, warns = [], []
    for d in skill_dirs():
        p = os.path.join(d, "SKILL.md")
        fm = parse_frontmatter(p)
        if fm is None:
            errs.append(f"{rel(p)}: frontmatter 缺失或未闭合")
            continue
        for key in ("name", "description"):
            if not fm.get(key):
                errs.append(f"{rel(p)}: frontmatter 缺 {key}")
        desc = fm.get("description", "")
        if "触发" not in desc:
            warns.append(f"{rel(p)}: description 无触发词，只能按名调用")
        n_desc = len(desc.encode("utf-8"))
        if n_desc > 600:
            warns.append(f"{rel(p)}: description {n_desc} 字节，占用上下文偏多（每条每轮都在窗口里）")
        if SEQ_RE.search(desc):
            warns.append(f"{rel(p)}: description 含步骤序列词，疑似流程摘要——只写何时用")
    return errs, warns


def check_catalog():
    errs = []
    expected = {e["name"]: e for e in (entry_for(d) for d in skill_dirs())}
    try:
        with open(CATALOG, encoding="utf-8") as fh:
            actual_entries = json.load(fh).get("catalog", [])
    except FileNotFoundError:
        return [f"{rel(CATALOG)}: 不存在，先跑 --write"]
    except json.JSONDecodeError as exc:
        return [f"{rel(CATALOG)}: JSON 解析失败 {exc}"]
    actual = {e["name"]: e for e in actual_entries}
    for name in sorted(expected.keys() - actual.keys()):
        errs.append(f"catalog 缺条目: {name}（目录存在但未登记）")
    for name in sorted(actual.keys() - expected.keys()):
        errs.append(f"catalog 多条目: {name}（无对应 SKILL.md 目录）")
    for name in sorted(expected.keys() & actual.keys()):
        if expected[name] != actual[name]:
            errs.append(f"catalog 条目过期: {name}（frontmatter 变了，跑 --write 同步）")
    return errs


LINK_RE = re.compile(r"\[[^\]]*\]\(([^)]+)\)")


def md_files(*roots):
    """遍历给定根下的 Markdown；扫描范围由调用方决定。"""
    for root in roots:
        for path in walk(root):
            if path.endswith(".md"):
                yield path


def link_files():
    """链接检查的范围：技能、脚手架、docs 与根 README。"""
    yield from md_files(SKILLS, SCAFFOLD, DOCS)
    root_readme = os.path.join(REPO, "README.md")
    if os.path.isfile(root_readme):
        yield root_readme


def check_links():
    errs = []
    for path in link_files():
        with open(path, encoding="utf-8") as fh:
            text = fh.read()
        for target in LINK_RE.findall(text):
            target = target.split("#", 1)[0].strip()
            if not target or target.startswith(("http://", "https://", "mailto:")):
                continue
            resolved = os.path.normpath(os.path.join(os.path.dirname(path), target))
            if not os.path.exists(resolved):
                errs.append(f"{rel(path)}: 断链 -> {target}")
    return errs


def find_duplicates():
    seen = {}
    warns = []
    for path in md_files(SKILLS, SCAFFOLD):
        with open(path, "rb") as fh:
            digest = hashlib.sha256(fh.read()).hexdigest()
        if digest in seen:
            warns.append(f"重复文件: {rel(path)} 与 {rel(seen[digest])}")
        else:
            seen[digest] = path
    return warns


def check_zero_ref():
    """零引用 = 没人用的资产 = 熵。SOP §11 第 4 项「哪条规则没生效过 → 删掉」的数据源。

    只查 scaffold/ 下的规则与模板；模板按部署目标名也认引用，清单本身不算引用证据。
    """
    warns = []
    targets = []
    for sub in ("policies", "templates", "sop", "agents"):
        targets += [p for p in walk(os.path.join(SCAFFOLD, sub)) if p.endswith((".md", ".tpl"))]
    manifest_path = os.path.join(SCAFFOLD, "templates", "templates.manifest")
    target_names = {}
    if os.path.isfile(manifest_path):
        with open(manifest_path, encoding="utf-8") as fh:
            manifest_lines = fh.read().splitlines()
        for line in manifest_lines:
            parts = [x.strip() for x in line.split("|")]
            if len(parts) >= 2 and parts[0] and not parts[0].startswith("#"):
                src = os.path.join(SCAFFOLD, "templates", parts[0])
                target_names[src] = [parts[1], os.path.basename(parts[1])]
    corpus = []
    for path in walk(REPO):
        if path == manifest_path:
            continue
        if path.endswith((".md", ".tpl", ".sh", ".py", ".json", ".manifest")):
            with open(path, encoding="utf-8", errors="ignore") as fh:
                corpus.append((path, fh.read()))
    for t in targets:
        names = [os.path.basename(t)] + target_names.get(t, [])
        if not any(p != t and any(n in text for n in names) for p, text in corpus):
            warns.append(f"{rel(t)}: 零引用（没有任何文件指向它；两个项目都没用就删）")
    return warns


TRIGGER_STOP = {"skill", "skills", "技能", "工具", "方法"}


def check_trigger_collision():
    """两个技能共享同一触发词 = 路由歧义。歧义要显式，不许悄悄长出来。"""
    warns = []
    owners = {}
    for d in skill_dirs():
        e = entry_for(d)
        for tok in re.split(r"[/、,，\s]+", e.get("触发词") or ""):
            tok = tok.strip()
            if len(tok) < 2 or tok.lower() in TRIGGER_STOP:
                continue
            owners.setdefault(tok, []).append(e["name"])
    for tok, names in sorted(owners.items()):
        uniq = sorted(set(names))
        if len(uniq) > 1:
            warns.append(f"触发词冲突「{tok}」: {' / '.join(uniq)}（路由要靠人判，收窄或合并）")
    return warns


def check_dimension_overlap():
    """两个技能的 references/dimensions.md 出现同名维度 = 同一判据存两处，容易各自演化分叉。

    同名不必然是重复：公开面与实现面可以同名（判"承诺写没写"与判"做没做对"是两件事）。
    所以只报提示，由人判该合并还是该改标题分层，不自动合并。
    """
    warns = []
    owners = {}
    for d in skill_dirs():
        ref = os.path.join(d, "references", "dimensions.md")
        if not os.path.isfile(ref):
            continue
        name = entry_for(d)["name"]
        with open(ref, encoding="utf-8") as fh:
            for line in fh:
                m = re.match(r"^##\s+\d+\s+(.+?)\s*$", line)
                if m:
                    owners.setdefault(m.group(1), []).append(name)
    for dim, names in sorted(owners.items()):
        uniq = sorted(set(names))
        if len(uniq) > 1:
            warns.append(f"维度重名「{dim}」: {' / '.join(uniq)}（同名不必然是重复，需判：合并或改标题分层）")
    return warns


def check_dimension_index():
    """SKILL.md 的维度概览与 references/dimensions.md 的标题是同一份东西的两处，必须一致。

    数字或名字对不上 = 读者按概览跳到正文找不到对应维度；改了标题忘改概览则静默腐化。
    比名时剥掉尾部括注（括注是补充说明，见 class 的 12 演进性（新增一类实体要改几处））。
    """
    errs = []

    def norm(s):
        s = re.sub(r"\s*[（(][^）)]*[）)]\s*$", "", s)
        s = re.sub(r"\s*/\s*", "/", s)
        return re.sub(r"\s+", " ", s).strip()

    for d in skill_dirs():
        dm = os.path.join(d, "references", "dimensions.md")
        sk = os.path.join(d, "SKILL.md")
        if not (os.path.isfile(dm) and os.path.isfile(sk)):
            continue
        name = entry_for(d)["name"]
        head = {}
        with open(dm, encoding="utf-8") as fh:
            for line in fh:
                m = re.match(r"^##\s+(\d+)\s+(.+?)\s*$", line)
                if m:
                    head[int(m.group(1))] = norm(m.group(2))
        if len(head) < 3:
            continue
        with open(sk, encoding="utf-8") as fh:
            lines = fh.read().splitlines()
        segs = []
        for line in lines:
            if re.match(r"^\d+\s+\S", line) and "·" in line:
                segs.extend(line.split("·"))
        idx = {}
        for seg in segs:
            m = re.match(r"^\s*(\d+)\s+(.+?)\s*$", seg)
            if m:
                idx[int(m.group(1))] = norm(m.group(2))
        if len(idx) < 3:
            continue
        for n in sorted(set(head) | set(idx)):
            if n not in idx:
                errs.append(f"{name}: SKILL.md 概览缺维度 {n}（正文为「{head[n]}」）")
            elif n not in head:
                errs.append(f"{name}: SKILL.md 概览有维度 {n}「{idx[n]}」，正文无对应标题")
            elif head[n] != idx[n]:
                errs.append(f"{name}: 维度 {n} 名称不一致（概览「{idx[n]}」/ 正文「{head[n]}」）")
    return errs


def check_router_coverage():
    """router §1 = 唯一手写路由表。catalog 有而 §1 表格行无 → 一条信号双修两病：
    索引缺项（router 定位是索引，缺项给的是错误答案而非空答案）+ 退役不可达
    （复盘只统计被派发的卡，无路由行 = 永远不会被派发 = 零命中永不出现）。
    判定只认 §1 的表格行（以 | 开头），正文提及不算路由。router 自身豁免。
    """
    errs = []
    router_path = os.path.join(SKILLS, "router", "SKILL.md")
    try:
        with open(router_path, encoding="utf-8") as fh:
            text = fh.read()
    except FileNotFoundError:
        return [f"{rel(router_path)}: 不存在"]
    try:
        with open(CATALOG, encoding="utf-8") as fh:
            names = [e["name"] for e in json.load(fh).get("catalog", [])]
    except (FileNotFoundError, json.JSONDecodeError):
        return []  # catalog 缺失/坏由 check_catalog 报，不重复
    section = text.split("## 1", 1)[-1].split("## 2", 1)[0] if "## 1" in text else text
    table_lines = [ln for ln in section.splitlines() if ln.strip().startswith("|")]
    for name in names:
        if name == "router":
            continue
        if not any(re.search(re.escape(name), ln) for ln in table_lines):
            errs.append(f"router §1 无路由行: {name}（索引缺项=错误答案；退役判据因此不可达）")
    return errs


def read_conf_section(path, section):
    """读 skills.conf 的某个分组；行内 # 之后为注释。"""
    entries = []
    in_section = False
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            s = line.strip()
            if s.startswith("["):
                in_section = s == f"[{section}]"
                continue
            if in_section and s and not s.startswith("#"):
                entries.append(s.split("#", 1)[0].strip())
    return entries


def router_table_lines():
    """router §1 的表格行；router 不存在时返回 None。"""
    router_path = os.path.join(SKILLS, "router", "SKILL.md")
    try:
        with open(router_path, encoding="utf-8") as fh:
            text = fh.read()
    except FileNotFoundError:
        return None
    section = text.split("## 1", 1)[-1].split("## 2", 1)[0] if "## 1" in text else text
    return [ln for ln in section.splitlines() if ln.strip().startswith("|")]


def check_router_manifest():
    """router §1 引用的技能必须出现在默认 skills.conf.tpl 的 [common]。
    默认模板是 bootstrap 部署的形状；缺一个 = 新项目按 router 路由却装不上。
    项目可以按需裁剪，但默认模板必须完整。
    """
    errs = []
    manifest_path = os.path.join(SCAFFOLD, "templates", "skills.conf.tpl")
    try:
        common = set(read_conf_section(manifest_path, "common"))
    except FileNotFoundError:
        return [f"{rel(manifest_path)}: 不存在"]
    try:
        with open(CATALOG, encoding="utf-8") as fh:
            entries = json.load(fh).get("catalog", [])
    except (FileNotFoundError, json.JSONDecodeError):
        return []  # catalog 缺失/坏由 check_catalog 报，不重复
    table_lines = router_table_lines()
    if table_lines is None:
        return [f"{rel(os.path.join(SKILLS, 'router', 'SKILL.md'))}: 不存在"]
    for e in entries:
        name = e.get("name")
        path = e.get("路径")
        if not name or name == "router":
            continue
        if not any(re.search(re.escape(name), ln) for ln in table_lines):
            continue  # check_router_coverage 会报，不重复
        if name not in common and path not in common:
            errs.append(
                f"router §1 引用 {name}，但默认 skills.conf.tpl [common] 未登记"
                "（新项目路由后装不上）"
            )
    return errs


def find_task_cards(root):
    """项目里的卡.md；跳过 .git / .claude / 依赖目录。"""
    out = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(
            d for d in dirnames if d not in SKIP_DIRS and d != ".claude"
        )
        if "卡.md" in filenames:
            out.append(os.path.join(dirpath, "卡.md"))
    return out


def check_project(project_root):
    """项目侧检查：
    1) router §1 引用但 skills.conf 未登记 → 警告（项目可按需裁剪）。
    2) 卡.md 的必装技能名不在清单/目录 → 错误（派发缺陷）。
    """
    project_root = os.path.abspath(project_root)
    manifest_path = os.path.join(project_root, "skills", "skills.conf")
    try:
        common = read_conf_section(manifest_path, "common")
        project = read_conf_section(manifest_path, "project")
    except FileNotFoundError:
        print(f"[错误] {os.path.relpath(manifest_path, project_root)}: 不存在")
        return 1
    allowed = set(common) | set(project)

    try:
        with open(CATALOG, encoding="utf-8") as fh:
            entries = json.load(fh).get("catalog", [])
    except (FileNotFoundError, json.JSONDecodeError):
        entries = []
    aliases = set(allowed)
    for e in entries:
        name = e.get("name")
        path = e.get("路径")
        if name:
            aliases.add(name)
        if path:
            aliases.add(path)
            aliases.add(os.path.basename(path))

    table_lines = router_table_lines()
    if table_lines is not None:
        for e in entries:
            name = e.get("name")
            path = e.get("路径")
            if not name or name == "router":
                continue
            if not any(re.search(re.escape(name), ln) for ln in table_lines):
                continue
            if name not in allowed and path not in allowed:
                print(
                    f"[警告] router §1 引用 {name}，但项目 skills.conf 未登记"
                    "（若本项目用该阶段，补 [common]）"
                )

    errs = 0
    for path in find_task_cards(project_root):
        with open(path, encoding="utf-8") as fh:
            for lineno, line in enumerate(fh, 1):
                # 兼容独立 bullet「- 必装技能：…」与新模板单段内的「…；必装技能: …；…」。
                for m in re.finditer(r"(?:^|[\s；;])必装技能[:：]\s*([^；;\n]+)", line):
                    raw = m.group(1).strip()
                    if "<" in raw or ">" in raw:
                        continue  # 模板占位
                    # 只校验「纯技能名列表」。卡是人写的 markdown，正文一旦夹带说明文字，
                    # 切分必然把句子当技能名——实测「cpp-exemplars。」「交接注明取舍）。」
                    # 「router+iso+policies」全被当成技能名报错，一条真问题都没有。
                    # 含中文、括号、+ / 的行由人读，脚本不判。
                    if not re.fullmatch(r"[\s`,a-zA-Z0-9\-，、]+", raw):
                        continue
                    for token in re.split(r"[,，、]", raw):
                        token = token.strip().strip("`").strip()
                        if not token or token in {"无", "none", "N/A"}:
                            continue
                        if token not in aliases:
                            print(
                                f"[错误] {os.path.relpath(path, project_root)}:{lineno} "
                                f"必装技能「{token}」不在 skills.conf"
                            )
                            errs += 1
    return 1 if errs else 0


def check_skills_readme():
    """skills/README.md 的技能表必须与 catalog 路径一致。
    它只是人类索引；不一致 = 第二个数据源，迟早给出错误答案。
    """
    readme = os.path.join(SKILLS, "README.md")
    try:
        with open(readme, encoding="utf-8") as fh:
            lines = fh.read().splitlines()
    except FileNotFoundError:
        return [f"{rel(readme)}: 不存在"]
    start = next(
        (i for i, ln in enumerate(lines) if ln.strip().startswith("| 技能 |")), None
    )
    if start is None:
        return [f"{rel(readme)}: 找不到技能表"]
    paths = []
    for ln in lines[start + 2:]:
        if not ln.strip().startswith("|"):
            break
        m = re.search(r"\]\(([^)]+)\)", ln)
        if not m:
            continue
        link = m.group(1).strip().removesuffix("/")
        link = link.removesuffix("/SKILL.md")
        paths.append(link)
    try:
        with open(CATALOG, encoding="utf-8") as fh:
            entries = json.load(fh).get("catalog", [])
    except (FileNotFoundError, json.JSONDecodeError):
        return []
    want = {e["路径"] for e in entries if e.get("路径")}
    got = set(paths)
    errs = []
    for p in sorted(want - got):
        errs.append(f"skills/README.md 技能表缺 {p}（catalog 有）")
    for p in sorted(got - want):
        errs.append(f"skills/README.md 技能表多 {p}（catalog 无）")
    return errs


# 标记允许 `<!-- toc：说明 -->` 形态（前缀匹配），闭合标记必须精确 `<!-- /toc -->`
TOC_BLOCK_RE = re.compile(r"<!-- toc[^>]*-->\s*(.*?)\s*<!-- /toc -->", re.S)


def check_toc():
    """带 <!-- toc --> 标记的规范：TOC 条目数必须等于全文 ## 节数。
    TOC 漂移 = 锚点失效 = 「只读命中段」（上下文卸载的唯一可执行形态之一）不可执行。
    """
    errs = []
    for path in md_files(SCAFFOLD):
        with open(path, encoding="utf-8") as fh:
            text = fh.read()
        m = TOC_BLOCK_RE.search(text)
        if not m:
            continue
        items = len(re.findall(r"^- \*\*§\d", m.group(1), flags=re.M))
        sections = len(re.findall(r"^## ", text, flags=re.M))
        if items != sections:
            errs.append(f"{rel(path)}: 节级 TOC 条目 {items} ≠ ## 节数 {sections}（锚点漂移）")
    return errs


def main():
    if "--write" in sys.argv:
        data = build_catalog()
        os.makedirs(os.path.dirname(CATALOG), exist_ok=True)
        with open(CATALOG, "w", encoding="utf-8") as fh:
            json.dump(data, fh, ensure_ascii=False, indent=2)
            fh.write("\n")
        print(f"已生成 {rel(CATALOG)}：{len(data['catalog'])} 条")
        return 0

    if "--project" in sys.argv:
        i = sys.argv.index("--project")
        if i + 1 >= len(sys.argv):
            print("用法: python3 scaffold/skill-lint.py --project <项目根>", file=sys.stderr)
            return 2
        return check_project(sys.argv[i + 1])

    fm_errs, fm_warns = check_frontmatter()
    errs = (fm_errs + check_catalog() + check_links() + check_router_coverage()
            + check_router_manifest() + check_skills_readme() + check_toc()
            + check_dimension_index())
    warns = (fm_warns + find_duplicates() + check_zero_ref() + check_trigger_collision()
             + check_dimension_overlap())
    for w in warns:
        print(f"[警告] {w}")
    for e in errs:
        print(f"[错误] {e}")
    print(f"--- 技能 {len(skill_dirs())} 个 / 错误 {len(errs)} / 警告 {len(warns)}")
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main())
