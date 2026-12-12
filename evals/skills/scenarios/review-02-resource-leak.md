---
skill: ai-code-review
must:
  - "src/config.py"
  - "P1"
  - "文件句柄"
should:
  - "with"
  - "异常"
  - "资源"
min_should: 2
forbid:
  - "建议优化"
  - "注意资源"
---

评审下面 diff：

```python
+ def read_config(path):
+     f = open(path)
+     return json.load(f)
```
