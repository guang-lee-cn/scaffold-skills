# 硬化路线图（pre-1.0）

> 当前基线：`v0.2.0-rc.6`（`467d918`），CI `check` 已通过。
> 原则：不再加核心功能；先把已有判据接上执行路径，再补语言与真实项目验证。

## P0 硬化

- [ ] `check-all` 的部署冒烟覆盖 Python / C++ / Rust 三种 `--lang`，不只 C++
- [ ] `run_gate` 增加常驻自测：环境变量前缀（`PATH=... cargo`）与真正缺命令各一条负例
- [ ] CI 增加多语言 matrix（至少 Python / C++ / Rust 的 bootstrap + check-deploy）
- [ ] 旧项目迁移辅助：`SCAFFOLD_ROOT`、模板补齐、技能重链、版本 tag 的一步式脚本或 `check-deploy --fix` 建议

## P1 语言与验证

- [ ] Go 重工程语言包（`operations/lang/go.md` + gates/deps 示例）
- [ ] Python 重工程补充（不只轻原型速查）
- [ ] Rust exemplars / 专门 review 维度（所有权、Send/Sync、async 取消、unsafe）
- [ ] 真实项目多人 / worktree / CI 门禁完整试跑一轮

## P2 文档与工具

- [ ] 根 README 与 scaffold README 的目录/清单去重
- [ ] CI 加 shellcheck / actionlint（工具可用时）
- [ ] 为 `check-all` 增加可读的失败摘要（当前逐条输出，CI 日志偏长）

## 研究待办

- [x] 研究 `pstack skills`：定位仓库、能力边界、与当前 scaffold/router 的重叠
- [x] 研究 `superpowers skills`：定位仓库、最近更新、可借鉴/可替换的部分

## 研究结论（2026-12-12）

- **superpowers**：`obra/superpowers`，MIT，官方 marketplace 插件；15 个组合技能，最新 `v7.1.0`（2026-12-12），最新提交 `522986da`。更新重点是减少不必要的提问、小修可跳过设计/计划、worktree 与未提交文件的安全清理、执行计划不在 `main` 上擅自提交。可借鉴其“快路径 + 安全清理”，不要替换本仓的项目门禁/证据/飞轮。
- **pstack**：上游 `cursor/plugins` 的 `harness/pstack/claude-code`，当前 `0.15.51`，60 个技能、23 个 playbook、23 条 principle，`poteto-mode` 编排；Cursor-first。Claude Code 端口落后：`shiwenbin1617/pstack` 同步到 `0.15.36`（2026-11-12），`anhermon/pstack-claude` 基于 `0.15.10`（2026-10-04）。若要采用，优先上游或更新端口；不要直接引旧端口。pstack 与 `iso` / `router` / `ai-code-review` 重叠大，适合按 playbook/principle 选摘，不适合整包并入。

## 遗留 issues（来自 `docs/issues.md`）

> 不阻塞 rc.8；按价值排序。I-01 仍在 verifying，I-07/I-08/I-11/I-12/I-13/I-14 已闭合。

- [ ] **I-01 P1**：harness 已建（3 技能 × 3 场景）；commit 已有 doubao 10 场景真实样本，其余技能仍缺
- [x] **I-11 P1**：根 README 技能清单改为指针
- [x] **I-12 P1**：评测增加 `--check` 期望矩阵，退出码区分工具健康与候选结果
- [x] **I-13 P1**：`docs/` 死链已移除，断链检查扩到 docs 与根 README
- [x] **I-14 P1**：C5/TDD 口径统一；C1–C6 模板与检查接线；测试设计/API 演化/配置面/模块边界 references 已补
- [x] **I-07 P1**：枚举扫描面已扩到技能表、conf 示例与评测场景；`perf`/`revert` 入枚举
- [x] **I-08 P1**：场景 04/09 的 type 已合法；`run.sh` 启动时校验全部场景
- [ ] **I-10 P2**：项目 `commit-lint.conf` 仍可覆盖 `TYPES`；`check-deploy` 未校验
- [ ] **I-03 P2**：非 tag HEAD 的版本警告改成可操作提示（用 tag worktree / 接受 dev 并记偏离），不是“零警告”
- [ ] **I-05 P3**：`skills/review/` 与根 `review/` 的命名歧义，补说明或重命名
- [ ] **I-06 P3**：根 README 与 `scaffold/README` 目录清单去重，只留一份权威
