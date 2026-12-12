# 第三方技能库（监控与引用）

> 定位：只**监控、评估、按需引用**优质第三方 skills 库；不整包复制、不自动执行、不替代本仓的 `skills/`。
> 数据源：`catalog.json`；`check-updates.py` 负责校验与查新。

## 规则

1. **默认不 vendor**：引用仓库链接与 pin 版本/commit；需要借用时只抄最小片段，保留原许可证与出处。
2. **先看许可证**：MIT / Apache-2.0 可评估；GPL / 不明许可证不进入。
3. **pin 住**：记录 `pinned` 与 `last_checked`；不接受“latest”漂移。
4. **不执行第三方脚本/钩子**：只读技能文本；安装或运行第三方插件前单独评审。
5. **不重复权威**：第三方技能只作为方法/样本参考；本仓的 policies、SOP、门禁仍是权威。
6. **看维护与验证密度**：最近发布/提交、issue 响应、下游真实使用；star 数不算验证。

## 状态

| 状态 | 含义 |
|---|---|
| `track` | 持续跟踪，已明确可借鉴点 |
| `selective` | 只选摘部分 playbook / principle，不整包并入 |
| `stale` | 端口或分支落后上游，不直接用 |
| `reference-only` | 只作历史/思路参考 |
| `rejected` | 评估后不采用，保留理由 |

## 查新

```bash
python3 3rd/check-updates.py            # 联网查 GitHub release / 最新 commit
python3 3rd/check-updates.py --offline  # 只校验 catalog.json（CI 用）
```

联网查新只打印报告，不修改 catalog；确认后再手工更新 `pinned` / `latest_seen` / `last_checked`。

## 当前条目

以 `catalog.json` 为准；当前包括：

- `superpowers`（track）：官方 marketplace 插件，借鉴快路径与 worktree 安全规则
- `pstack-upstream`（selective）：选摘 playbook / principle，不整包并入
- `pstack-shiwenbin` / `pstack-anhermon`（stale）：Claude Code 端口落后，不直接用
- `agent-skills`（reference-only）：已移除，只留历史参考
