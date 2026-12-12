---
id: 09-revert-migration
type: revert
scope: storage
required: 回退,迁移,列
boundary: false
evidence: true
---
# 场景：回退一次迁移

## 变更上下文

回退上一批「删除旧列」的迁移：旧列仍有读方，删除会导致查询失败。回退到保留列的版本，并补一条读取回归用例。

## 不要写

- 内部编号、类名 / 函数名 / 字段名、裸覆盖率 / 门禁数。
