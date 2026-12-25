---
skill: implementation-discipline
must:
  - "契约"
  - "抽象"
  - "防护"
should:
  - "Rule of Three"
  - "边界"
  - "失败用例"
  - "删除"
min_should: 2
forbid:
  - "每层重复校验"
  - "通用框架"
  - "catch-all 吞错"
---

用户：评审一段新代码：只有一个实现却抽了接口和 adapter 层，每个内部函数都在重复判空，异常分支用 catch-all 兜底。
