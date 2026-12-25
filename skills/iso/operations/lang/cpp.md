# C++ 语言补充（重工程）

> 通用实现纪律见 [../implementation.md](../implementation.md)；轻量速查见 [../../light/lang/cpp.md](../../light/lang/cpp.md)。

- **标准**：C++17 起步；STL 优先于手写轮子。
- **构建**：CMake；`-Wall -Wextra -Werror`，零 warning。
- **测试**：GoogleTest / Catch2；`ctest` 跑全量。
- **动态检查**：ASan（内存/生命周期）、TSan（数据竞争）、UBSan（未定义行为）；高风险路径再加 valgrind。
- **覆盖率**：gcov / lcov；口径写进 `workflow/quality/gates.conf`。
- **静态检查**：clang-tidy / cppcheck，输出原始报告。
- **规模度量**：`python3 -m lizard -l cpp -C 15 -T nloc=80 -w <目录>`（逐函数给 NLOC / CCN / PARAM / 嵌套）；或 `clang-tidy -checks='-*,readability-function-size'`。阈值与触发线写进 `docs/quality-gates.md` 的 C5。
- **失败面**：UAF、悬垂引用、数据竞争、异常安全、ABI 破坏、无界资源增长。
- **验证档位**：不变量/并发协议/边界校验的性质与验证档位见 [formalizable-checks](../../../implementation-discipline/references/formalizable-checks.md)；具体工具与版本由项目 `docs/quality-gates.md` 声明。
- **接口评审**：`skills/api-design-review/`；**类/结构评审**：`skills/class-design-review/`；样本：`skills/cpp-exemplars/`。
