---
id: 02-fix-cache-ttl
type: fix
scope: storage
required: 过期,缓存,清理
boundary: false
evidence: true
---
# 场景：过期缓存未清理

## 变更上下文

查询缓存项过期后，索引里仍然保留旧条目，后续读取继续命中过期值。修复方式是清理路径同时删除过期索引项，并补回归用例。

## 不要写

- 内部编号、类名 / 函数名 / 字段名、裸覆盖率 / 门禁数。
