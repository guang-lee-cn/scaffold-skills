# pj-config（新项目唯一参数落点）

> 由 bootstrap 生成。生成时会把 `SCAFFOLD_ROOT` 作为快照写入各模板产物；脚手架搬家后旧快照不会自动更新，按 `check-deploy.sh` 报出的断链同步（确认差异后用 `bootstrap --force` 重建，默认保留活台账）。
> 已装载的技能是绝对路径软链、`install-skills.sh` 的源库默认也写死在 $HOME 下：搬完必须重跑一次 `install-skills.sh`（以及 `--worktrees`），再跑 `check-deploy.sh` 确认。

项目名: __PROJECT__
语言/运行时: __PROJECT_LANG__
仓库: <git remote>
分支/基线: __BRANCH__
账号/身份: <no-identity-不提交>
SCAFFOLD_ROOT: __SCAFFOLD_ROOT__
脚手架版本: __SCAFFOLD_REV__
脚手架标签: __SCAFFOLD_TAG__
门禁: 见 workflow/quality/gates.conf
文档: workflow/delivery/（开发状态.md 唯一接口，架构师唯一写者）
项目特有 skills: 项目根 skills/（本项目独有；公共可复用的走 回流候选.md）
术语表: workflow/delivery/术语表.md
执行形态: <单检出 | git worktree 并行（需 install-skills.sh --worktrees）>
QA 独立验证: <可用隔离方式：独立 worktree / 独立 BUILD_DIR / 项目树外临时目录 / 仅只读；方法自选；不填按不支持隔离验证>
QA 构建树: <隔离区路径；仓库外或 .gitignore；仅只读写「无」>
QA 专用域号段: <a-b | 无>
重构建锁: </tmp/<项目>-build.lock>
环境类型: <wsl2 | linux-desktop | ssh-remote>（决定 tool-bridge.md 走哪条分支）
产物落点:
  设计文档: <路径>          # 没有就写「无」
  评审记录: workflow/delivery/<日期>/<卡号>/评审.md
  复盘报告: workflow/delivery/<日期>/复盘报告-<批次>.md
  门禁产物: quality/runs/<日期>/<run-id>/