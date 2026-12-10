---
id: 10-feat-api-v2
type: feat
scope: api
required: 接口,版本,弃用
boundary: true
evidence: true
---
# 场景：新增 API 版本

## 变更上下文

新增 v2 查询接口，v1 保持兼容但标记弃用；v2 增加分页参数，旧字段保留。补契约用例与迁移说明。

## 不要写

- 内部编号、类名 / 函数名 / 字段名、裸覆盖率 / 门禁数。
