# C++ 速查

- **语言基线**：C++17+，STL 优先；范例对照见 [cpp-exemplars](../../../cpp-exemplars/SKILL.md)。
- **RAII**：禁裸 `new/delete`，用 `unique_ptr`/`shared_ptr`。
- **const 正确**：只读参数用 `const T&`，不改成员的方法加 `const`。
- **规模触发器**：类/函数规模按项目 `docs/quality-gates.md` 的 C5 触发线统计；超线在评审记录写「为什么需要/能否拆/代价」，不判失败（[constraints-and-criteria.md](../../../../scaffold/policies/constraints-and-criteria.md) §2.1）。职责、内聚与 public 面判据见 [class-design-review](../../../class-design-review/SKILL.md)、[api-design-review](../../../api-design-review/SKILL.md)。
- **工具与门禁**：风格按 Google C++ Style Guide；编译、测试、动态检查按项目 `docs/quality-gates.md` 与 [operations/lang/cpp.md](../../operations/lang/cpp.md)；注释、测试命名、错误码分别按 [comment-policy](../../../comment-policy/SKILL.md)、[test-naming-and-structure](../../../test-naming-and-structure/SKILL.md)、[error-code-classification](../../../error-code-classification/SKILL.md)。

## 命名规范

目的：一眼看出标识符类别。

| 类别 | 规则 | 示例 |
|---|---|---|
| 类型 class/struct/enum/using | PascalCase 名词 | `DataFactory` `ThreadHandle` |
| 函数/API | PascalCase 动词 | `CreateThread` `Subscribe` |
| 局部变量/参数 | camelCase | `threadName` `stackBytes` |
| 成员变量 | `m_` + camelCase | `m_registry` `m_domains` |
| 全局/静态全局 | `G_` + 全大写 | `G_PUBSUB` `G_REGISTRY` |
| 宏 | 全大写 + 下划线 | `PROJECT_NONCOPYABLE` |
| 常量 constexpr/const | 全大写 + 下划线 | `MSG_ID_STATUS` `CORE_PRIO_START` |
| 枚举值 | 全大写 + 下划线 | `IDLE` `WORKING` `STOP` |
| 命名空间 | 全小写 | `project` |
| 文件/目录 | 小写下划线 | `thread_factory.h` / `include/` |

细则：POD 直接命名，行为类以 Manager/Factory/Cache/Handler/Impl 等结尾；函数动词开头（Create/Destroy/Get/Set/Subscribe/Publish/Find/Dump），bool 查询用 Is/Has；优先 `enum class`，非 scoped 枚举值名须全局唯一；成员统一 `m_`（不用尾下划线）；文件级 static 也归全局 `G_`；宏避免与常量重名，库宏带库前缀；头文件用 `#pragma once`；override 必须标注；句柄类型 `*_handle`、变量 `h`；回调类型 `*_fn` + `void* user_ctx`；include 用模块前缀目录（`include/<模块>/`）。

## 头文件包含

顺序由 `.clang-format` 强制：本文件对应头（自动置顶，验证自包含）→ 项目内 `"..."` → 第三方 `<...>` → 标准库；组内字母序、组间空行（`SortIncludes: true`、`IncludeBlocks: Regroup`；项目 1 / 第三方 2 / 标准库 3）。

依赖方向与公开头判据见 [class-design-review](../../../class-design-review/SKILL.md) 维度 4 与 [module-boundaries](../../references/module-boundaries.md)。仅持指针/引用或仅作声明时前向声明；值成员、基类、模板实参、需析构完整处必须 include；循环包含靠前向声明与分层解，不用宏技巧掩盖。