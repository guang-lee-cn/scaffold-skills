---
skill: ai-code-review
must:
  - "src/cache.cpp"
  - "P0"
  - "数据竞争"
should:
  - "锁"
  - "复现"
  - "证据"
min_should: 2
forbid:
  - "建议加强测试"
  - "注意并发"
---

评审下面 diff：

```cpp
+ // worker 线程调用
+ void Cache::put(const Key& k, const Value& v) {
+   map_[k] = v;
+ }
```
