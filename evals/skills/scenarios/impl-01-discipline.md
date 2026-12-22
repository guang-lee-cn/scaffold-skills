---
skill: implementation-discipline
must:
  - "契约"
  - "红绿"
  - "异常注入"
  - "过度抽象"
  - "过度防御"
should:
  - "边界一次"
  - "结构性"
  - "Walking Skeleton"
  - "证据"
min_should: 2
forbid:
  - "先写实现再补测试"
  - "catch-all 吞错"
  - "只测 happy path"
---

用户：开始实现上行转发通道，涉及 MQTT 与 DDS 两个端口。请给出编码阶段的实现纪律、异常注入范围和交接需要的证据。