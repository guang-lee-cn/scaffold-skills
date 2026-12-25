# Light —— 轻原型轨道

> 父级 [../SKILL.md](../SKILL.md)：轨道选择、通过标准、硬约束在父级；这里只给轻原型的阶段与产出。

## 按规模定深度

| 规模 | 判断信号 | 步骤 |
|---|---|---|
| 原型 | 验证/Demo/试试/跑通，< 1 周 | discover 核心问题 → 直接实现 |
| 小工具 | 脚本/CLI/工具/转换，单模块，1-4 周 | discover → implement |
| 业务系统 | 平台/服务/系统，多模块，> 1 月 | discover → design → implement → deliver |

判断后先告知用户「我判断这是 [规模]，流程深度 [描述]，对吗」，不替用户默认。

索引：[discover.md](discover.md) 问题与范围；[design.md](design.md) 架构草图（可跳过）；[implement.md](implement.md) 实现与确认点；[deliver.md](deliver.md) 测试与交付；[lang/cpp.md](lang/cpp.md) · [go.md](lang/go.md) · [python.md](lang/python.md) · [rust.md](lang/rust.md)。

用户可随时说「跳过设计直接写」「先写代码后补文档」「回到需求改范围」「只做集成测试」；跳转不回退上游、不记偏离。出现第二子系统或模块共享契约、需对外交付接口或文档、改动会破坏已上线行为任一条，切回重工程并把已写结论搬过去。