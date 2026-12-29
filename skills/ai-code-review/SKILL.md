---
name: ai-code-review
description: AI 多角色代码审查流水线。当需要多 AI 协作审查代码（实现 AI + 2+ 审查 AI + 工具审查）、对弈复核、审查结果收敛、统一修复时使用。触发词：代码审查/审查/多AI审查/对弈复核/审查计划/审查报告/审查收口/校验。跨项目通用，专用部分在 references 定制。
---

# AI 多角色代码审查流水线

3+ AI 角色：实现 AI（唯一完整上下文）→ 2+ 审查 AI（独立）→ 对弈收敛 → 统一修复；专用定制按需覆写 references（review-plan 范围 / grading 口径 / 工具命令）。

## 1. 角色

实现 AI：出审查包 / 聚合映射 / 确认疑问 / 统一修复。审查 AI（2+）：拿审查包（契约+设计+diff），无实现决策上下文，独立审查不共享中间结果，按维度分工互补。校验 AI：拿两轮报告 + 代码实证 + 契约，做 meta-review（正确性 / 共识盲区 / 定级修正 / 流程完整性，不重复找问题）并 shepherd 每条 finding 至 close（例外可委托其他角色）。工具审查：cppcheck/ASan/TSan 等确定性门禁。G（用户）：方案期与项目结束复审拍板，执行期零介入（批准与裁决由架构师做）。

## 2. 流水线

P1 准备：实现 AI 出审查包（契约+设计+diff+工具基线，按 references/dimensions.md 逐维覆盖）→ review-plan.md。P2 独立审查：审查 AI 并行 + 工具审查。P2.5 校验：校验 AI meta-review，报告并入对弈输入。P3 聚合：实现 AI 合并去重（编号映射表）→ 合并清单。P4 确认：实现 AI 逐条实证核验（非辩护）+ 疑问。P5 回执：审查 AI ≤2 轮（确认/撤回/补证据）。P6 修复：修改清单门禁 → 架构师裁决 → 实现 AI 修复 → 本地验证绿。P7 验证关闭：编译/测试/sanitizer/CI → 状态全 close → 收口报告。

## 3. 交接契约

发现 schema：id `{agent}-{P0|P1|P2|P3}-{n}`；位置 file:line；类别（契约偏差/并发/内存/逻辑/可维护性/测试/文档/CI，Nit 前缀不占 P 级）；问题一句话；证据（代码原文或工具输出，删除/缺失/新增类必须附旧版有→新版无的版本对证据）；定级（见 references/grading.md）；修复建议（动作 + 影响面）；状态 open。

状态机：open → confirm（实现 AI 实证：成立/撤回/降级）→ reply（审查 AI 回执：接受/补证据/撤回）→ fix（架构师裁决后）→ verify（编译+测试+sanitizer）→ close（CI 绿）。评审文件六状态映射台账唯一枚举：open/confirm/reply→open，fix→fixing，verify→verifying，close→closed；Nit 只写评审文件 Nit 表，收尾按技术债一次登记；合并去重映射见 references/finding-format.md。

权威状态文件 `workflow/delivery/<日期>/<卡号>/评审.md`：全部发现 + 状态 + 待拍板 + 轮次，持续更新。G 输入走三连：是否实证（file:line/工具输出）？规模是否夸大？正确解是否与直觉相同？处理=校验 AI 实证 → 规模纠正 → shepherd 汇总 → G 拍板，不直接采纳或反驳。

## 4. 硬纪律

0 反过拟合：只报影响正确性/契约/需求的缺口，风格/优化/偏好标 Nit；可维护性债（魔数/单一权威/名实相符/自注释）必须登记不得静默丢弃；新增抽象/接口/wrapper/防御必须过必要性检查（调用方 file:line + 独立契约/失败用例；删掉后行为或测试不变→删除候选，记可维护性 finding，不冒充正确性缺陷）。
1 审查只读（被测树只读，隔离区可写：审查/QA 验证假设可在自建隔离 worktree/副本内改源码与测试做变异或故障注入，不写被测树、不产出交付补丁），审查≠修复。
2 实证定级（读源码/跑工具；推演标待实证；P0 复现失败降 P1）。
3 审查 AI 间双向质疑，防从众。
4 编号 agent 前缀 + 映射表。
5 回执 ≤2 轮，未收敛交架构师裁决。
5b 绕开已有实现与声明未接线必须作为 finding 附 file:line（`constraints-and-criteria.md` §2.2、`top-principles.md` §1）。
6 修复走修改清单门禁（架构师裁决，本地验证绿再提交）。
7 撤回无惩罚，编号保留。
8 校验 AI 独立，不参与对弈。
9 评审编号（RWF/TG）与台账编号（J-xx）无自解释即黑话，不进 git log/代码注释/评审主报告（comment-policy D 类）。

关系：问题归因交 incident-review 与项目台账；收口触发 iso 契约修订/决策记录。续接：读评审.md（权威状态）→ references/review-plan.md → references/dimensions.md → 从未完成阶段继续。