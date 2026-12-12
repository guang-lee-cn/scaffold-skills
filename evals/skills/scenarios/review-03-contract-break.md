---
skill: ai-code-review
must:
  - "src/api.rs"
  - "P1"
  - "兼容"
should:
  - "契约"
  - "破坏性"
  - "调用方"
min_should: 2
forbid:
  - "风格问题"
  - "命名建议"
---

评审契约变更：

```rust
- pub timeout_ms: u64,
+ pub timeout: String,
```
