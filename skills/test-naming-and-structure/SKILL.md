---
name: test-naming-and-structure
description: 测试用例命名、结构规范与用例设计完备性。编写/评审测试时判定：用例名是否行为语义（GWT）、内部变量/helper 是否领域语义化、流程是否该抽函数（AA-FCP）、断言放哪；以及等价类/边界值/状态迁移/正交组合/数据分布是否覆盖。触发词：测试命名/用例命名/GWT/AA-FCP/Rule of Three/测试结构/helper/活文档/测试设计/用例完备性/等价类/边界值/正交组合/覆盖矩阵/造数形态/数据分布/部分缺失。
---

# 测试用例命名与结构

按需读：用例覆盖设计（等价类/边界值/状态迁移/正交成对组合/覆盖说明）→ [references/test-design-completeness.md](references/test-design-completeness.md)；造数（行为承诺谓词、谓词真值四形态、存量分布假设、假覆盖）→ [references/data-shape-and-assumptions.md](references/data-shape-and-assumptions.md)。

术语：中间件/库的「业务」=框架外部可观察行为本身；业务化命名=领域语义化（如「未 ready 的请求必须回 UNSUPPORTED」），不是产品业务语言或实现细节；基准为项目术语表。

用例名（单元/集成一律）：GWT 三段式，以领域行为表达。内部命名（integration 行为验证类）：流程按场景叙述组织，helper/变量按术语表命名（`owned_participant`/`late_reply`/`overloaded_server`）；三限定：仅行为验证类（设施验证类保持技术命名）；should 级不进门禁，按建议标注；增量应用不一次性大重命名。单元测试内部豁免：替身/注入（fake_clock/mock channel/畸形输入）内部命名可技术化，用例名仍须 GWT。

AA-FCP：Arrange 复合构造（≥3 步）抽 `make_*`/`given_*` helper，Rule of Three（≥3 用例重复才抽），一行构造不抽；Act 内联在 TEST 体内（抽出后读用例需跨函数拼装，活文档受损）；Assert 红线不进 helper（失败定位差、意图模糊）。helper 无状态、输入全参数化，测试间不共享可变状态；零重复不预先抽。

证明「已释放/已归零/可删除」的断言必须配正对照：只在删除释放步骤后变红不算证据（可能红在别的字段，如 `host_deletable` 红在 teardown 标志而非 `delete_rc`）；写法是在资源还活着时跑同一判据确认给出另一值，再跑释放后那次，两次输出都进证据；缺正对照按「不可判」，不签通过。