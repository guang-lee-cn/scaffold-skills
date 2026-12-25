# C++ 速查

- **C++17+**，STL 优先——替换对照见 [cpp-exemplars](../../../cpp-exemplars/SKILL.md)。
- **RAII**：禁裸 `new/delete`，用 `unique_ptr`/`shared_ptr`。
- **const 正确**：只读参数 `const T&`，不改成员的方法加 `const`。
- **类规模**：头文件 ≤ 150 行，源文件 ≤ 250 行，公有方法 ≤ 9 个（纯数据类型不受限）。
- **函数规模（触发器）**：嵌套 ≤ 4、圈复杂度 ≤ 15、入参 ≤ 5、函数体 ≤ 80 行；超线不判不合格，须在评审记录写「为什么需要/能否拆/代价」，缺判断按未通过。
- **可读性看信息块密度**：80 行线性流程优于 30 行深嵌套；`token/NLOC` 常态 4–7，显著偏高说明一行塞多件事（仅测量报告，不作通过条件）。
- **注释**：只写为什么/已知限制/TODO；判据见 [comment-policy](../../../comment-policy/SKILL.md)。
- **编译**：`-Wall -Wextra -Werror` 零警告；风格按 Google C++ Style Guide。
- **测试**：Google Test，命名 `TEST_F(ClassName, Given_When_Then)`；单测通过 ASan。

## 命名规范

目的：一眼看出标识符类别。

| 类别 | 规则 | 示例 |
|---|---|---|
| 类型 class/struct/enum/using | PascalCase 名词 | `DataFactory` `ThreadHandle` |
| 函数/API | PascalCase 动词 | `CreateThread` `Subscribe` |
| 局部变量/参数 | camelCase | `threadName` `stackBytes` |
| 成员变量 | `m_` + camelCase | `m_registry` `m_domains` |
| 全局/静态全局 | `G_` + 全大写 | `G_PUBSUB` `G_REGISTRY` |
| 宏 | 全大写 + 下划线 | `DETSCHED_NONCOPYABLE` |
| 常量 constexpr/const | 全大写 + 下划线 | `MSG_ID_STATUS` `CORE_PRIO_START` |
| 枚举值 | 全大写 + 下划线 | `IDLE` `WORKING` `STOP` |
| 命名空间 | 全小写 | `detsched` |
| 文件/目录 | 小写下划线 | `thread_factory.h` / `include/` |

细则：POD 直接命名，行为类以 Manager/Factory/Cache/Handler/Impl 等结尾；函数动词开头（Create/Destroy/Get/Set/Subscribe/Publish/Find/Dump），bool 查询用 Is/Has；优先 `enum class`，非 scoped 枚举值名须全局唯一；成员统一 `m_`（不用尾下划线）；文件级 static 也归全局 `G_`；宏避免与常量重名，库宏带库前缀；头文件用 `#pragma once`；override 必须标注；句柄类型 `*_handle`、变量 `h`；回调类型 `*_fn` + `void* user_ctx`；错误码 int 返回，0 成功、非 0 失败，errno 风格；include 用模块前缀目录（`include/detsched/`）。

## 头文件包含

顺序由 `.clang-format` 强制：本文件对应头（自动置顶，验证自包含）→ 项目内 `"..."` → 第三方 `<...>` → 标准库；组内字母序、组间空行（`SortIncludes: true`、`IncludeBlocks: Regroup`；项目 1 / 第三方 2 / 标准库 3）。

评审红线（工具判不了）：分层方向单向，上层可包含下层，禁反向；业务层不包含实现层头；公开头不拉私有实现头或重量级实现链（见 class-design-review 维度 4）。仅持指针/引用或仅作声明时前向声明；值成员、基类、模板实参、需析构完整处必须 include。用到什么包含什么，最小包含；循环包含靠前向声明与分层解，不用宏技巧掩盖。