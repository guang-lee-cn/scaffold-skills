# C++ 速查

- **C++17+**，STL 优先——具体替换对照（`string_view`/`optional`/`variant`/`span`/`<algorithm>`/`chrono`）见 [cpp-exemplars](../../../cpp-exemplars/SKILL.md)
- **RAII**：禁止裸 `new/delete`，用 `std::unique_ptr` / `std::shared_ptr`
- **const 正确**：不修改的参数用 `const T&`，不修改成员的方法加 `const`
- **类设计**：头文件 <= 150 行，源文件 <= 250 行，公有方法 <= 9 个（纯数据类型不受限）
- **函数规模（触发器）**：嵌套 <= 4 层、圈复杂度 <= 15、入参 <= 5、函数体 <= 80 行；超线不判不合格，须在评审记录写「为什么需要 / 能否拆 / 代价」，缺判断按未通过
- **可读性看信息块密度，不看行数**：80 行线性流程优于 30 行深层嵌套；`token/NLOC` 常态 4–7，显著偏高说明一行塞了多件事（只进测量报告，不作通过条件）
- **注释**：只写「为什么 / 已知限制 / TODO」三样；判据与四分类见 [comment-policy](../../../comment-policy/SKILL.md)
- **编译**：`-Wall -Wextra -Werror` 零警告
- **风格**：Google C++ Style Guide
- **测试**：Google Test，命名 `TEST_F(ClassName, Given_When_Then)`
- **内存**：单元测试通过 ASan

## 命名规范（C/C++）

**目的：从命名一眼看出标识符类别（类型/API/变量/宏）。**

| 类别 | 规则 | 示例 | 辨识 |
|---|---|---|---|
| 类型（class/struct/enum/using） | PascalCase，名词 | `DataFactory` `ThreadHandle` | 名词首字母大写 |
| 函数/API（自由函数 + 类方法） | PascalCase，动词 | `CreateThread` `Subscribe` | 动词首字母大写 |
| 局部变量 / 参数 | camelCase | `threadName` `stackBytes` | 小写首字母 |
| 成员变量 | `m_` + camelCase | `m_registry` `m_domains` | `m_` 前缀 |
| 全局 / 静态全局变量 | `G_` + 全大写 | `G_PUBSUB` `G_REGISTRY` | `G_` 前缀 |
| 宏 | 全大写 + 下划线 | `DETSCHED_NONCOPYABLE` | 全大写、无类型 |
| 常量（constexpr/const） | 全大写 + 下划线 | `MSG_ID_STATUS` `CORE_PRIO_START` | 全大写、有类型 |
| 枚举值 | 全大写 + 下划线 | `IDLE` `WORKING` `STOP` | 全大写 |
| 命名空间 | 全小写 | `detsched` `std` | 小写 |
| 文件 | 小写 + 下划线 | `thread_factory.h` | 小写 |
| 目录 | 全小写 | `include/` `src/` | 小写 |

### 头文件包含

1. **顺序**（机器执行）：本文件对应头（自动置顶，验证自包含）→ 项目内头 → 第三方 → 标准库；组内字母序，组间空行。由 `.clang-format` 强制，人不背：

```yaml
SortIncludes: true
IncludeBlocks: Regroup
IncludeCategories:
  - Regex: '^"'         # 项目头（对应头自动置顶）
    Priority: 1
  - Regex: '^<[^/>]+>'  # 标准库
    Priority: 3
  - Regex: '^<'         # 第三方
    Priority: 2
```
2. **分层方向单向**（工具判不了，靠评审红线）：上层可包含下层，禁止反向。业务层不包实现层头；公开头不拉私有实现头、不拉重量级实现链（见 class-design-review 维度 4）
3. **前向声明优先于包含**：仅持指针/引用或仅作声明时前置声明；值成员、基类、模板实参、需要析构完整性处必须 include
4. **最小包含**：用到什么包含什么；一个实现单元包含过公开头，不构成随手拉实现头的理由
5. **断环靠分层**：循环包含用前向声明与分层解开，不用宏技巧掩盖
6. **防护**：`#pragma once`

### 细则

1. **类型**：名词；数据 POD 直接命名，行为类以 `Manager/Factory/Cache/Handler/Impl` 等词尾
2. **函数**：动词开头（`Create/Destroy/Get/Set/Subscribe/Publish/Find/Dump`）；bool 查询用 `Is/Has` 开头
3. **枚举**：优先 `enum class`；非 scoped enum 的值泄漏到外层作用域，**值名须全局唯一**
4. **成员变量**：统一 `m_` 前缀（不用尾下划线），与局部变量区分
5. **全局变量**：静态存储期（含文件级 static）统一 `G_` 前缀 + 全大写，与宏/常量区分
6. **常量**：编译期 `constexpr` 全大写；类内静态常量同规则
7. **宏**：全大写；避免与常量重名；库宏带库前缀（如 `DETSCHED_`）
8. **文件/目录**：小写下划线；include 用模块前缀目录（`include/detsched/`）
9. **头文件防护**：`#pragma once`
10. **虚函数**：override 必须标注 `override`
11. **句柄**：类型名 `*_handle`（如 `detmw_handle`），变量用 `h`
12. **回调**：类型 `*_fn` + `void* user_ctx` 传上下文
13. **错误码**：int 返回，0=成功、非 0=失败，统一 errno 风格

