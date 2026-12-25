---
skill: implementation-discipline
must:
  - "红用例"
  - "根因"
  - "契约"
should:
  - "归因"
  - "失败用例"
  - "调用点"
  - "证据"
min_should: 2
forbid:
  - "调用点加 if 兜底"
  - "直接加重试"
  - "先修代码再补测试"
---

用户：上行转发通道偶发在停止过程中丢消息，先帮我修掉，顺便把超时也兼容一下。
