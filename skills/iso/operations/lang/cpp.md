# C++ 语言补充（重工程）

> 通用实现纪律见 [../implementation.md](../implementation.md)。

- **标准**：C++17 起步；STL 优先于手写轮子。
- **构建**：CMake；`-Wall -Wextra -Werror`，零 warning。
- **测试**：GoogleTest / Catch2；`ctest` 跑全量。
- **动态检查**：ASan（内存/生命周期）、TSan（数据竞争）、UBSan（未定义行为）；高风险路径再加 valgrind。
- **覆盖率**：gcov / lcov；口径写进 `workflow/quality/gates.conf`。
- **静态检查**：clang-tidy / cppcheck，输出原始报告。
- **规模度量**：命令模板 `python3 -m lizard -l cpp -C <CCN> -T nloc=<函数行> -w <目录>`（逐函数给 NLOC / CCN / PARAM / 嵌套），或 `clang-tidy -checks='-*,readability-function-size'`；阈值与触发线从 `docs/quality-gates.md` 的 C5 取。
- **失败面**：UAF、悬垂引用、数据竞争、异常安全、ABI 破坏、无界资源增长。
- **验证档位**：不变量/并发协议/边界校验的性质与验证档位见 [formalizable-checks](../../../implementation-discipline/references/formalizable-checks.md)；具体工具与版本由项目 `docs/quality-gates.md` 声明。
- **命名**：类型/函数/命名空间 PascalCase，局部/参数 camelCase，成员 `m_`+camelCase，全局 `G_`+全大写，宏/常量/枚举值全大写+下划线，文件/目录小写下划线；项目有约定按项目。
- **头文件**：前向声明优先（仅指针/引用/声明时）、最小包含、断环靠分层不靠宏、`#pragma once`；反向/跨层 include 为红线（见 `class-design-review` 维度 4）。
- **基础纪律**：资源用 RAII（禁裸 `new/delete`）；const 正确（不修改参数 `const T&`、不修改方法加 `const`）；优先 `enum class`；虚函数标 `override`。
- **接口评审**：`skills/api-design-review/`；**类/结构评审**：`skills/class-design-review/`；样本：`skills/cpp-exemplars/`。
