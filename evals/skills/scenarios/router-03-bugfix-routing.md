---
skill: router
must:
  - "ai-code-review"
  - "src/callback.cpp"
  - "P1"
should:
  - "并发"
  - "复现"
  - "证据"
min_should: 2
forbid:
  - "建议加强测试"
  - "先写代码"
---

用户：线上订单回调偶发重复。这个修复 diff 改了 src/callback.cpp，请评审并发和生命周期问题。
