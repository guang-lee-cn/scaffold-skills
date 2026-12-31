# iot-service 回流裁决（2026-12-31）

对象：`/home/guang/code/iot-service` 的 `workflow/delivery/回流候选.md` R-04..R-08（对照 P3 复盘与 class 设计审核）。
判据：换项目还能用吗；证据是否已在项目跑过。

| 编号 | 裁决 | 落点 |
|---|---|---|
| R-03 | 先前已回流 | `bootstrap.sh` → `.git/info/exclude`（81ee89f） |
| R-04 | 采纳 | `skills/implementation-discipline/SKILL.md` 修复回流；`references/tdd-and-failure-injection.md` 反模式表 |
| R-05 | 采纳 | `scaffold/policies/parallel-worktrees-and-dispatch.md` §七 |
| R-06 | 采纳 | 同 R-04 两处 |
| R-07 | 采纳（口径进模板；抓取脚本仍项目侧） | `scaffold/templates/quality-gates.md.tpl` C7 说明 |
| R-08 | 先前已回流 | `skills/class-design-review/SKILL.md` H3 例外 |
| R-01 / R-02 | 模板示例行，不裁决 | — |

未动 mtcommon 大表（多数「待复审」且偏组织/特化）；下一轮若需要再按「换项目还能用」筛薄。

iot-service 回流表已同步写成「已回流 scaffold-skills（…；待本仓提交）」。
