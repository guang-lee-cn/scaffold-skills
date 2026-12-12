skills: ai-code-review
artifacts: 评审报告
policies: ai-code-review/SKILL.md, constraints-and-criteria.md
dispatch: 独立审查；finding 必须带 file:line 与复现命令
reason: src/callback.cpp 的 P1 并发问题需要证据；先复现，再定级。
