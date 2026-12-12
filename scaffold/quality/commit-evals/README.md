# commit 行为回归（10 场景）

> 目的：换模型 / 改 prompt / 改 skill 后，确认提交信息质量没有退化。
> 边界：本目录**不调用模型**。模型生成候选 message，放到 `candidates/<模型>/<场景>.txt`，再由本目录评分。

## 布局

```text
commit-evals/
├── scenarios/                 # 10 个变更上下文；每个含 type/scope、必需词、边界/证据要求
├── candidates/<模型>/<id>.txt # 每个模型对每个场景产出的 commit message
├── score.py                   # lint + 机械 rubric
├── run.sh                     # 遍历候选，输出 PASS/FAIL 矩阵
└── README.md
```

## 跑

```bash
bash scaffold/quality/commit-evals/run.sh
# 或指定候选目录；也可以直接传一个模型目录
bash scaffold/quality/commit-evals/run.sh /path/to/candidates
bash scaffold/quality/commit-evals/run.sh /path/to/candidates/model-a
```

候选文件名必须与场景 id 一致，例如 `scenarios/01-feat-restart.md` 对应
`candidates/<模型>/01-feat-restart.txt`。

`candidates/example-good` 与 `example-bad` 是评分器自检样例：前者应全过，后者应被拒。
直接跑 `bash scaffold/quality/commit-evals/run.sh` 可以看到 2 PASS / 2 FAIL 的对照。

## 评分

每条候选同时过两层：

1. **形状**：调用 `quality/commit-lint.sh`，`SCOPES` 用场景声明的 scope。lint 不过直接 FAIL。
2. **机械 rubric**：
   - 标题 type/scope 与场景一致；
   - 必需词全部出现（问题词，不是实现词）；
   - 需要边界时出现 `Scope:` / 「不做」/「不在本提交」等；
   - 需要证据时出现 `Run:` / 用例 / 测试 / 回归 / 验证 / 复现；
   - 无类名/函数名（`::`、`()`）；
   - 无出处的覆盖率/门禁数字，除非有 `Run:`。

机械分只管形状与覆盖，**不管“人能不能读懂”**。可读性用四问人工/独立模型复核：

1. 改了什么？
2. 为什么改？
3. 什么没做？
4. 证据在哪？

## 记录

每轮跑完，把结果记成矩阵（模型 × 场景），并写清模型版本、skill 版本、日期：

| 场景 | model A | model B |
|---|---|---|
| 01-feat-restart | PASS | FAIL: 缺 why |
| 02-fix-cache-ttl | PASS | PASS |

## 规则

- 场景是合成的，不要放真实业务数据、内部域名、密钥。
- 候选 message 是模型产出，不是人工修过的；人工修过的只算“上限”。
- 换模型后先跑全量；连续两轮都过的场景可以考虑退役或加难度。
