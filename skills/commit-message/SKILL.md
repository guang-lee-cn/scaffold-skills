---
name: commit-message
description: 写提交信息与整理 git log 时用。按变更类型给正文骨架、好坏对照与四问自检（改了什么 / 为什么 / 不做什么 / 证据在哪），让没参与过的人只读 message 就能复核。触发词：commit/提交信息/git log/提交说明/写 commit。
---

# 提交信息

规范正文在 [commit-messages.md](../../scaffold/policies/commit-messages.md)，机械形状由 `quality/commit-lint.sh` 与 commit-msg 钩子执行；本技能只给方法与反例。message 是任务卡「提交意图」五字段的投影，不是 diff 流水账。

| type | 正文顺序 |
|---|---|
| `feat` | 问题→新能力→边界→用例/文档 |
| `fix` | 症状→根因→修法→红/绿证据 |
| `refactor` | 行为不变→移动了什么→为什么→用例不变 |
| `perf` | 基线→改动→测量口径→结果 |
| `chore` | 改了什么→为什么→run id |
| `docs` / `test` / `style` / `revert` | 改了什么→为什么→影响面 |
| `merge` | 合并来源与目标，正文说明为何合并 |

好坏对照：bad 写「AnchorRecord 增加可选 deleted_rows…」读者不知写行基线是什么、为什么改。good 写行为：进程崩溃计数归零，重启用库内最大行号与库外校验记录重建写入/清理行数；删除先提交数据库再写校验记录并记实际删除行数；启动修复在行数下降但非切库时补记删除量；补重启与崩溃用例并同步 PRD。无类名/函数名/内部编号，四问都能答。

提交前四问（只读 message 不看 diff）：改了什么、为什么改、什么没做、证据在哪。答不上重写；git log 是给未来读者的。

不写：类名/函数名/字段名（公共契约名例外）——写行为；内部编号（Q14、C3、I-xx）——写改动做了什么；裸指标——证据用 `Run: <run-id>`；只有作者懂的词——换具体事件名/白话或查 `workflow/delivery/术语表.md`。

边界：机械形状由 lint 判，本技能不替代 lint，也不替评审判断正确性。