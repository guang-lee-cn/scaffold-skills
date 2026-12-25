# 提交信息（唯一权威）

格式只在本文定义，其他处只引用不复制（复制即分叉）。

## 1. 格式

```
<type>(<scope>): <做了什么>

1. <改动>
2. <改动>——<为什么，只有不显然的才写>

验证：<用例名>（回退则红）   # 仅 fix
Fault: <公司编码>            # 仅公司级故障编码系统
Run: <run-id>                # 证据归档，指向 quality/runs/
Scope: <本提交明确不做的>     # 可选边界说明
Split: <为什么不能拆>        # 仅正文 5–6 条；与 Why-many 二选一
```

标题 ≤72 字符，祈使句，句末无句号，只写做了什么不写理由；结构三段：标题→分条→按需 trailer。一条一句（分条内换行长句不合格），默认 ≤4 条、硬上限 6 条、正文 ≤10 行；5–6 条须在正文加 `Split:` 或 `Why-many:`，>6 条拆提交。正文编号分条，一条一个改动；空正文不合格（Merge 自动生成除外）；只写 what/why 不写 how。写行为不写代码标识（类/函数/字段名不进标题正文，公共契约名例外）。不写裸指标（覆盖率/门禁数/耗时），证据用 `Run:`/`Commit:`/`Result:` trailer。日志/事件名写具体值（`ingest.mount_failed`）。术语首次用术语表白话解释列，commit 不写括号解释。自检：陌生人 30 秒读懂。

## 2. type 枚举（冻结）

`feat` / `fix` / `refactor` / `perf` / `test` / `style` / `chore` / `docs` / `merge` / `revert`。

`docs` 只改文档（注释随代码走）；枚举只有本行一份，项目配置不得覆盖 `TYPES`，`check-all` 比对 lint 默认值与技能表。`perf` 只用于行为不变以性能为目标的改动，正文给基线、测量口径与结果，无测量用 `refactor`。`revert` 只撤销既有提交并点名对象或原因，不伪装成 `fix`。`style` 只允许格式化输出；顺带结构改动可在同提交但正文点名哪处与为什么格式化做不到。`merge` 仅用于合并提交，标题同样 ≤72。自造 type 须改本文件并说明理由。scope 由项目在 `commit-lint.conf` `SCOPES` 声明（留空不校验），短名不接受全路径，`pj-config.md` 只引用。

## 3. 编号、代号与署名

内部编号默认不带（台账编号、卡号、问题号、决策编号、run id、变异编号只在内部文档）；标题一律不带阶段/批次/里程碑代号（`EP-xx`、`S3`、`M2`）。黑话与隐藏背景禁止，判据是陌生人 30 秒读懂。唯一例外：登记进公司级故障编码系统时写 `Fault: <编码>`。禁止 AI 工具署名（`Co-Authored-By` 等）；禁止协作元信息（产物移出版本库/工作区不变脏/QA 取阅归 `.gitignore`/脚本头/README）；项目无关变更根本不该提交（见 `git-rules.md` 归属）。门禁数据归档（chore）允许正文 trailer 写 run id 与 commit，标题仍不写。

## 4. 示例

```
feat(core): stop double-completing a late reply

1. complete_reply 的 Pending→Replied 改 CAS，迟到回复只加计数
2. pending 表加 late_reply 计数——原先迟到与丢失现象相同，无法区分

验证：LateReplyAfterTimeoutIsDropped（回退 CAS 则用例红）
```

```
chore(quality): archive the gate run from the merged tree

Run: EP-05-20261025T183820Z
Commit: daafe8a20
Result: 10/10 PASS
```

## 5. 判定

`quality/commit-lint.sh`（bootstrap 装成 commit-msg 钩子）管 type、标题长度、分条数、正文行数、AI 署名、内部代号，`--selftest` 验证判据。管不了的靠三条自检：去掉标题正文能否说清做了什么；fix 有无「回退则红」用例；有无「团队懂陌生人不懂」的词。规则进执行路径才算存在。