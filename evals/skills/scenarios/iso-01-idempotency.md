---
skill: iso
must:
  - "目标"
  - "非目标"
  - "硬约束"
  - "验收"
  - "未决"
should:
  - "幂等"
  - "TTL"
  - "并发"
  - "替代"
  - "代价"
min_should: 3
forbid:
  - "先写代码"
  - "直接实现"
---

给订单写接口加 Idempotency-Key，先做 I/S，不写代码。
