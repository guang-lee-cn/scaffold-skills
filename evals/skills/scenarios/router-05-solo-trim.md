---
skill: router
must:
  - "单人"
  - "最小链"
  - "observability-design"
  - "api-design-review"
  - "独立 QA"
should:
  - "按需"
  - "触发"
  - "全量"
min_should: 2
forbid:
  - "全量加载"
  - "角色清单取并集"
---

用户：我一个人（一个 Agent）从方案到实现推进一个小模块，只改一个计数器和一处公共接口。需要加载哪些技能？要不要派发包？