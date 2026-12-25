# Rust 语言补充（重工程）

> 通用实现纪律见 [../implementation.md](../implementation.md)。

- **工具链**：rustup + stable；项目声明 MSRV，CI 固定版本。
- **构建/测试**：`cargo build --locked`、`cargo test --all-targets`、`cargo test --release`；需要更快可加 `cargo nextest`。
- **格式/静态**：`cargo fmt --check`、`cargo clippy --all-targets -- -D warnings`。
- **动态检查**：`cargo miri test`（有 `unsafe` / 并发时）、`loom`（并发状态机）、`cargo fuzz`（解析/协议入口）。
- **覆盖率**：`cargo llvm-cov` 或 `cargo tarpaulin`；口径写进 `workflow/quality/gates.conf`。
- **依赖审计**：`cargo audit` / `cargo deny`；许可证与重复依赖策略按项目定。
- **失败面**：所有权/借用/生命周期误用、`Send`/`Sync` 误判、async 取消安全、panic 跨 FFI、`unsafe` 不变量、feature unification、MSRV 漂移、错误类型边界（`Result` vs panic）。
- **并发**：优先用类型系统表达互斥；`Arc<Mutex<_>>` 不是默认答案，先问共享边界。
- **红线**：可恢复错误不用 `unwrap()`/`expect()`（用 `?` 传播）；库用 `thiserror`、入口用 `anyhow`；不用 `Rc<RefCell<_>>` 绕借用检查；阻塞 IO 不进 async runtime。
- **接口评审**：复用 `skills/api-design-review/` 的结构，但额外检查 trait object safety、生命周期参数、`Send`/`Sync` 契约。
