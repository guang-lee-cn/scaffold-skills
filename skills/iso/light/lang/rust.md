# Rust 速查

- **工具链**：rustup + stable；提交前 `cargo fmt --check`、`cargo clippy --all-targets -- -D warnings`。
- **错误处理**：库用具体错误类型（`thiserror`），应用入口用 `anyhow`；不用 `unwrap()` 掩盖可恢复错误。
- **所有权**：优先借用，必须拥有时才 `clone` / `to_owned`；不要用 `Rc<RefCell<_>>` 绕过借用检查。
- **并发**：`Send`/`Sync` 是契约；共享状态先问边界，再选 `Arc<Mutex<_>>` / channel / actor。
- **async**：取消安全要显式检查；不要把阻塞 IO 放进 async runtime。
- **unsafe**：每块 `unsafe` 写安全不变量；能用安全抽象就不用。
- **测试**：`#[test]` + 集成测试；`cargo test --all-targets`；有 unsafe/并发时加 `cargo miri test`。
- **依赖**：`cargo audit` / `cargo deny`；锁文件入库，构建用 `--locked`。
