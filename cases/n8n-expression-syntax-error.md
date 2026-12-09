# CI 用例：`n8n-expression-syntax-error`

> **状态：已实测（n8n 3.5.4，2026-12-10）。** 下面的结果表与「实测报错原文」逐字取自
> `results/expression-syntax-error/3.5.4/`，不是设想值。

| Field | Value |
| --- | --- |
| n8n version | 3.5.4 |
| Image digest | `docker.n8n.io/n8nio/n8n@sha256:711ef4abc9c40831af146ee4ee462761af299e24b204d05544f1f95acb325da2` |
| Exit code | 1 |
| Run | https://github.com/globepro/sogoh-labs/actions/runs/48348678675/job/148462823085 |
| Results | `results/expression-syntax-error/3.5.4/` |
| Measured | 2026-12-10 |

## 用途

This case exists to compare the parser-level error text against the runtime node-reference error in n8n-expression-error.

对照结论：两种报错都是 `NodeOperationError`、`level: warning`、`shouldReport: true`——文案不同，错误对象形状相同。三案完整对照见仓库 `README.md` 的 `## Cases` 节。

## 触发条件

Manual Trigger → Edit Fields（`n8n-nodes-base.set`，typeVersion 3.4），字段 `customerName` 的表达式是
一个未闭合的函数调用：`={{ $json.order.customer.name.toUpperCase( }}`。括号少一个 `)`，这个字符串
本身就不是合法表达式，与输入数据无关；Manual Trigger 不产出 item，执行不需要任何前置数据。

## 实测报错原文

```
invalid syntax
```

| 项 | 值 |
| --- | --- |
| 错误类型 | `NodeOperationError` |
| `level` | `warning` |
| `shouldReport` | `true` |
| `context` | `{"parameter":"assignments","itemIndex":0}` |
| 触发节点 | Edit Fields（`n8n-nodes-base.set` v3.4） |
| 表达式 | `={{ $json.order.customer.name.toUpperCase( }}` |
| 栈首行 | `NodeOperationError: invalid syntax at ExecuteContext.execute (.../nodes/Set/v2/manual.mode.ts:243:9)` |
| 出处 | `results/expression-syntax-error/3.5.4/exec.log`（run 归档的 `out/exec.log`） |

同日同 run 的附加观察（**不是**本用例的原因）：

- `import.log` 中 386 条迁移全部为 `Finished migration`，0 条 `ERROR`——一次性 CLI 容器方案未触发 `duplicate column name`。
- `list-workflow.log` 显示 `evidExprSyntax01|repro-expression-syntax-error`，命名卷跨 step 保留成功。
- `Failed to start Python task runner in internal mode. because Python 3 is missing` 出现 1 次，属镜像内缺 Python 3 的启动提示。

对照用语（写正文时只许这样描述）：`Referenced node doesn't exist` 是**引用层**错误（表达式引用了 workflow 里不存在的节点），`invalid syntax` 是**语法层**错误（表达式本身不合法）；两者文案不同但错误对象形状一致。

## 所选畸形写法与理由

选的是 `={{ $json.order.customer.name.toUpperCase( }}`（右下角少一个 `)`），没有采用 `={{ 1 + }}`
或未配对的 `[`。理由三条：

1. **不依赖具体解析器实现**：未配对的括号在任何表达式语法下都非法，不押注某个解析器对「尾部二元运算符」
   或「未配对方括号」的处理差异（不同实现可能把后者当成字面字符）。
2. **最像真实手误**：读者从别处复制一段 `toUpperCase()` 调用时被截断，就长这样；它对应的报错文本对目标查询
   `n8n expression error` 最有代表性。
3. **不引入第二个变量**：`$json.order.customer.name` 只是被解析的字符串内容，解析阶段用不到运行时数据，
   因此不会和「深路径取不到值」这另一类现象混在一起。

## 反例设想（看起来会失败，实际不会）

- 表达式**合法**、但运行时值为 `undefined`：`={{ $json.order.customer.name }}` 在空输入下不报错。
  **已在 3.5.4 实测**：`n8n-expression-empty-path`（run
  [#48351702920](https://github.com/globepro/sogoh-labs/actions/runs/48351702920/job/148473752700)，
  exit code 0，输出 `{"customerId": null}`，`results/empty-path/3.5.4/`）。此前 1.123.104 的旧读数作废，
  引用只用 3.5.4 这条。
- 表达式**语法合法**、但引用了不存在的节点：`={{ $('Missing').item.json.x }}` → 报 `Referenced node doesn't exist`。
  这一条**已在 3.5.4 实测**（run [#48346007372](https://github.com/globepro/sogoh-labs/actions/runs/48346007372)），
  但它属于 `n8n-expression-error`，不是本用例的观测对象。
- `={{ 1 + }}`、`={{ $json['a' }}` 这两种变形**未做对照测量**，不得声称它们与所选写法产生同一文案。

## 结构

2 个节点：Manual Trigger → Edit Fields。无分支、无错误处理、无凭据字段（`credentials` 已清空）。
顶层 `id` = `evidExprSyntax01`，`name` = `repro-expression-syntax-error`；CI 触发时 `case_name` 用
`expression-syntax-error`，与 `results/` 下既有的 `expression-error`、`json-parse-error` 命名一致。
