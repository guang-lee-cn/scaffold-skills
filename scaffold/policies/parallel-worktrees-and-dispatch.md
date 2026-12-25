# 并行工作树与派发（多 agent 机械规则）

适用：同一项目 ≥2 个会写文件的 agent 同时干活；不适用只读调研、单 agent、门禁串行窗口。判据来源见 `sop/collaboration-flow.md`「并行度由共享可变资源决定」，本文只补机械动作。

## 一、一棵树一个写者

每个写文件的 agent 各占一棵 `git worktree`，分支 `lane/<卡名>`；主检出只做集成与基线构建，不承载写者。同树双写者会把对方半成品卷进提交；实测三 agent 共树撞 `index.lock`，`git add -A` 提交他人未完成文件。

## 二、并行上限按文件清单判

划卡列每张卡文件清单，交集非空即串行；按模块划会漏共享头（`facade_impl.hpp`、`Context.hpp`）。一张卡不拆两人，两张卡不共文件。只读验证与独立树构建不占写者名额但占重构建名额（§5.1）。

## 三、技能装载

`bash scaffold/install-skills.sh --project <主检出> --worktrees`。对 worktree 直接 `--project <wt>` 会报缺清单（`skills/skills.conf` 在主线，项目侧 `skills/` 常被忽略），属设计如此。`--user` 只兜底不作默认。校验：输出 `worktree 合计: 声明 N / 就绪 N / 缺失 0`，缺失不为 0 等于现场无规范。

## 四、提交纪律

只用 `git add <显式路径>`，禁 `git add -A`、`git commit -a`、`git commit .`。一卷一分支，合回主线用 `--ff-only` 或 rebase，不 squash（哈希保留，run 与 QA 记录按哈希指认）。

## 五、构建隔离与资源护栏

一棵树一个 build 目录（`build-<lane>`），禁用主树 build 目录编 worktree 源码。跨 agent 全局锁：`flock /tmp/<项目>-build.lock`（构建）、`/tmp/<项目>-net.lock`（网络/端口用例），锁名写进 `pj-config.md`。并发构建 `-j` 之和不超过核数。

同一时刻只允许一个重构建：全量门禁、sanitizer、valgrind、QA 独立构建互斥（并行会变慢且取证读数失真）。QA 独立构建同样取全局构建锁，`-j` 与内存上限按 `pj-config.md`，产物不写回被测树。边界放到 VM/容器层，不靠每个脚本启发式；示例 WSL：`.wslconfig` `processors=<核数-2>`、`memory=<实测单卡峰值×并发数×1.2>`、`swap=0`（溢出时让内核 OOM 杀构建而不是 swap 风暴拖死 IDE）。探针判据：轻探针延迟 > 空闲基线 10 倍即饱和，无基线用 5 s，先到者为准，成立即降并行或等完成。`nice` 不是护栏，有效的是少放一个重任务。

## 六、门禁是全局互斥资源

门禁证据口径 `dirty == 0` 且 `commit == HEAD`，run 期间被测树不得被写；并行档下门禁不是每 lane 一份，合完再跑且停写。QA 独立 worktree/BUILD_DIR 的构建、单测、变异不写被测树，不受 dirty 约束，但重构建仍受 §5.1 互斥；已有产物的只读单测（不依赖共享域号/端口）可与门禁并行。QA 独立构建是交叉验证，不替代批次门禁。

## 七、合并顺序

按依赖拓扑合，被依赖者先合；每合一条跑门禁再发下一波；合完立刻 `git worktree remove`。

## 八、并行判据

主检出 `git status --porcelain` 为空；每条 lane `git show --stat` 只含本卡清单路径；提交不含别人正在改的路径；主树 build 未被 lane 源码污染（产物时间戳早于 lane 提交作废）；构建期间 `load(1m) ≤ nproc`（常态）、取证/测量期 `≤ nproc×0.5`；可用内存 ≥2 GiB（swap=0 尤其），轻探针延迟 ≤ 空闲基线 10 倍（无基线 ≤5 s）；QA 独立构建记录能指到 worktree、BUILD_DIR、commit 与命令且被测树未改。

## 九、项目侧落值

`pj-config.md` 写：锁文件路径、单次门禁耗时、并发 `-j` 上限、`skills.conf` 是否入库（决定 `--worktrees` 能否直接用）、资源边界（核数/内存/交换上限落点与当前值）与重构建互斥方式、QA 独立验证（worktree 根/BUILD_DIR/专用域号段/能否与门禁并行）。

## 十、进度可见性

并行 lane 用受管后台任务暴露进度（每 5–10 s 快照：分支/HEAD/脏文件数/最近提交/编译进程数），不用 nohup 脱离任务系统（宿主 UI 看不见等于无状态）。快照只读 git 与 `/proc`，不写仓库、不参与门禁，不跑构建或测试。`wsl bash -c` 含 `$()`、`$i`、`||`、`|` 的命令写成脚本文件执行。