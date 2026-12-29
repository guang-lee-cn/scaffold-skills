# skills —— 技能库

本仓库只存**方法**：流程编排、验收面纪律、产出格式、操作型事务清单。实现步骤与判断路径不进技能——理由与判据见 [scaffold/policies/skill-writing-principles.md](../scaffold/policies/skill-writing-principles.md)。

流程、政策、模板、门禁在 [scaffold/](../scaffold/)，那里才是判定性内容的家。

## 入口

先把 [router/](router/SKILL.md) 装上。它回答两件事：当前阶段该用哪个技能；架构师派活时必须把哪五样装进派发包（角色与技能边界 / 目标 / 边界 / 验收判据 / 证据落点；QA 的技能、文档、验证方式自选，只在报告列使用记录）。没有这一层，角色信息只活在对话里，压缩一次就没了。

## 现有技能（清单与计数以 [router/catalog.json](router/catalog.json) 为准，由 `skill-lint.py --write` 生成）

| 技能 | 管什么 |
|---|---|
| [router/](router/SKILL.md) | 阶段 → 技能路由；派发包五样；角色 → 技能入口表（QA 自选） |
| [commit-message/](commit-message/SKILL.md) | 提交信息：场景骨架、好坏对照、四问自检 |
| [iso/](iso/SKILL.md) | 项目从想法到交付：I/S/O 三阶段、子系统边界与变更耦合、重工程与轻原型两轨 |
| [implementation-discipline/](implementation-discipline/SKILL.md) | 编码实现纪律：正向设计与修复回流、主体功能红绿推进、异常注入补必要防护、边界一次解析、防过度抽象/防御、Walking Skeleton 按风险可选 |
| [ai-code-review/](ai-code-review/SKILL.md) | 多角色审查流水线：实现 AI + 2 审查 AI + 独立校验 |
| [review/incident-review/](review/incident-review/SKILL.md) | 事故复盘纪律（SRE × 中文复盘三源） |
| [architecture-support-brief/](architecture-support-brief/SKILL.md) | 评审答辩包：结论前置、可独立阅读 |
| [report/](report/SKILL.md) | 研究报告呈现层：可读、可落地、可追溯 |
| [research/](research/SKILL.md) | 技术调研执行层：8 大思考接口、完整研究流程、审计钩子三张表（成文呈现归 report） |
| [test-naming-and-structure/](test-naming-and-structure/SKILL.md) | 用例命名（GWT）、结构（AA-FCP）与设计完备性（等价类/边界/组合） |
| [comment-policy/](comment-policy/SKILL.md) | 注释四分类：留契约、迁决策、删复述、删治理 |
| [error-code-classification/](error-code-classification/SKILL.md) | 错误码两面判定：契约面 vs 观测面 |
| [observability-design/](observability-design/SKILL.md) | 观测面设计与评审：边界账本、信号契约、统一输出、多进程与 AI 分析 |
| [cpp-exemplars/](cpp-exemplars/SKILL.md) | 成熟 C++ 项目真实片段，作编码对照 |
| [notion-diagram/](notion-diagram/SKILL.md) | 文档风格架构图（SVG） |
| [essential-tool-install/](essential-tool-install/SKILL.md) | 关键工具缺失时报给人装，不降级跳过 |
| [class-design-review/](class-design-review/SKILL.md) | 类/结构体设计判定面：不变式承载、声明序、锁跨度、抽象、Rule of Zero |
| [api-design-review/](api-design-review/SKILL.md) | 公共 API 判定面：安装面闭包、类型精度、错误模型、ABI 扩展、误用成本、演化/废弃、配置面 |

路由数据源：[router/catalog.json](router/catalog.json)，由 `python3 scaffold/skill-lint.py --write` 从各 `SKILL.md` 的 frontmatter 生成，**不要手改**。

> 技能组 `review/` 是技能目录（如 `review/incident-review`）；仓库根 `review/` 是回流审计，两者不同层。

## 接入（清单是唯一权威）

1. 编辑 `<项目>/skills/skills.conf`，在 `[common]` 登记技能名，`[project]` 登记项目自有技能
2. `bash scaffold/install-skills.sh --project <项目根>`
3. `... --check` 校验，`... --prune` 清断链，`--worktrees` 一并装进并行工作树，`--user` 装到 `~/.claude/skills`，其他 Agent 用 `--target-dir <目录>` 指向其技能根

手工 symlink 视为漂移，`--check` 会报。默认模板列全公共技能以保证路由可解析；项目可按阶段删行裁剪，删后需补回才能路由到该技能。装载只代表盘上可读，不等于每轮全读（加载规则见 `router/SKILL.md` §3.1）。

默认布局是 Claude Code；其他 Agent 加载本仓时自行适配技能根与项目入口（可用 `--target-dir`），本仓不登记模型清单。

## 改完后自检

```bash
python3 scaffold/skill-lint.py            # frontmatter / catalog 一致性 / 死链 / 触发词冲突 / router 默认清单
python3 scaffold/skill-lint.py --project <项目根>  # 项目侧：router → skills.conf、卡.md 必装技能名
python3 scaffold/skill-lint.py --write    # 重新生成 catalog.json
bash scaffold/install-skills.sh --project <项目根> --check
find ~/.claude/skills -maxdepth 1 -type l ! -exec test -e {} \; -print   # 应为空
```
