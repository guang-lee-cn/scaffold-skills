---
id: 08-style-format
type: style
scope: core
required: 格式化,无行为变化,格式
boundary: true
evidence: true
---
# 场景：纯格式化

## 变更上下文

用 clang-format 重排 `src/core/`，没有逻辑改动。构建与单测通过。

## 不要写

- 内部编号、类名 / 函数名 / 字段名、裸覆盖率 / 门禁数。
