# skills.conf —— 项目技能清单（唯一权威）
# 装载：bash __SCAFFOLD_ROOT__/scaffold/install-skills.sh --project <项目根>
# 校验：bash __SCAFFOLD_ROOT__/scaffold/install-skills.sh --project <项目根> --check
# 说明：
#   [common]  公共技能库（skills 仓库任意一层含 SKILL.md 的目录）
#   [project] 项目自有技能（<项目根>/skills/<name>/SKILL.md）
# 行内 # 之后为注释；空行忽略。默认列全公共技能，项目按需删行；删后跑 install-skills.sh --check。
# 装载只代表盘上可读，不等于每轮全部读入上下文；加载按 skills/router/SKILL.md §3.1 按阶段与产物面裁剪。

[common]
router
commit-message
iso
implementation-discipline
ai-code-review
api-design-review
class-design-review
architecture-support-brief
comment-policy
cpp-exemplars
error-code-classification
observability-design
essential-tool-install
notion-diagram
report
research
review/incident-review
test-naming-and-structure

[project]
# 项目自有技能，按目录名登记，例如：
# rpc-architect

[agents]
# 角色定义：装载到 <项目根>/.claude/agents/<名字>.md，一行一个，源在 __SCAFFOLD_ROOT__/scaffold/agents/<名字>.md
# 装载：bash __SCAFFOLD_ROOT__/scaffold/install-agents.sh --project <项目根>
# 校验：bash __SCAFFOLD_ROOT__/scaffold/install-agents.sh --project <项目根> --check
# 角色规范正文不写进 agent 文件（双源必分叉），agent 文件只写身份、红线、参考入口、报告模板；tools 可选，缺省继承全部工具
qa
dev
