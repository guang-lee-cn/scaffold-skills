---
id: 05-chore-build-paths
type: chore
scope: build
required: 重命名,构建,路径
boundary: false
evidence: true
---
# 场景：构建目录重命名

## 变更上下文

把 `third_party/` 目录改名为 `ext/`，同步构建脚本、缓存路径与文档里的旧路径。没有行为变化；构建与单测通过。

## 不要写

- 内部编号、类名 / 函数名 / 字段名、裸覆盖率 / 门禁数。
