# 交付与发布（重工程）

输入：集成通过、质量能力满足、批次门禁有证据级 run。输出：可发布的版本与证据包；门禁未过不放行。

## 1. 上线三问（缺一不交付）

1. **核心用户旅程**：至少一条端到端用例覆盖主路径，并附本次运行的通过证据（用例名/命令/退出码）。
2. **回退路径**：谁按、多久内可回、命令或数据回滚方式；不可逆动作（删除/迁移/历史改写）先备份或快照并留证据。
3. **第一眼证据**：出问题时先看哪条日志/计数/返回码/告警，落点对应观测面声明（见 `observability-design`）。

## 2. 交付前核对

- 证据级门禁：`quality/runs/<日期>/<run-id>/summary.json` 中 `git.dirty == 0`、`git.commit` 为被测提交，C1–C7 按 `docs/quality-gates.md` 四态判定；未声明、未安装、降级不得静默当作通过（细则 `../references/quality-gates.md`）。
- 兼容与迁移：公共契约/配置/数据格式变更按 `design-proposal.tpl` §12 写明迁移步骤、回滚方式与已知限制。
- QA/评审：push 前有独立 QA 评审记录；签名、验证装置与用例入口同源迁移并列入交付清单（`scaffold/sop/collaboration-flow.md` §6）。
- 发布物：按 `scaffold/policies/git-rules.md` 的 `release` 单元写版本号、发布说明、变更/影响面与证据路径；发布说明落点由项目在 `pj-config.md` 产物落点声明。

## 3. 关批与收尾

批次关闭按 `scaffold/sop/collaboration-flow.md` §8/§11：复盘报告、规则命中表、批次指标、回流候选裁决齐全；项目结束复审落 `workflow/delivery/项目结束复审.md`（模板 `closeout-review.md.tpl`），不要用聊天结论代替。
