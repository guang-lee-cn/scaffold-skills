---
skill: implementation-discipline
must:
  - "契约"
  - "条件"
  - "调用点"
should:
  - "边界一次"
  - "失败用例"
  - "正向设计"
  - "不变量"
min_should: 2
forbid:
  - "无契约依据的判空"
  - "catch-all"
  - "预建接口"
---

用户：准备给上行转发通道新增设备配置加载能力，涉及配置文件输入和下游发布超时。请给出编码阶段的实现纪律和修复边界。
