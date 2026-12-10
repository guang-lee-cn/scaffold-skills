---
id: 03-refactor-subscription
type: refactor
scope: comm
required: 订阅,顺序,依赖
boundary: true
evidence: true
---
# 场景：订阅所有权迁移

## 变更上下文

订阅从存储层移到应用装配层：订阅由通信运行时持有，应用不再依赖存储；析构时先断订阅再停通信，绑定留在程序入口。行为不变。

新增析构顺序用例：存储先于通信运行时声明、接收方先于它构造；反转顺序应判红。

## 不要写

- 内部编号、类名 / 函数名 / 字段名、裸覆盖率 / 门禁数。
