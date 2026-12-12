---
id: 04-perf-export-batch
type: perf
scope: export
required: 导出,批量,耗时
boundary: true
evidence: true
---
# 场景：导出批量化

## 变更上下文

导出逐条写文件改为按批写入，单次导出的 P95 从 120ms 降到 35ms。API 与文件格式不变。

证据：压测命令与前后对比，口径为同一数据集、同一机器、各 100 次。

## 不要写

- 内部编号、类名 / 函数名 / 字段名；数字只放在测量口径或 Run trailer 里。
