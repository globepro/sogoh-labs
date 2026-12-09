# CI 用例：`n8n-expression-error`

> **状态：已实测（n8n 3.5.4，2026-12-10）。** 下面的结果表与「实测报错原文」逐字取自
> `results/expression-error/3.5.4/`，不是设想值。

| Field | Value |
| --- | --- |
| n8n version | 3.5.4 |
| Image digest | `docker.n8n.io/n8nio/n8n@sha256:711ef4abc9c40831af146ee4ee462761af299e24b204d05544f1f95acb325da2` |
| Exit code | 1 |
| Run | https://github.com/globepro/sogoh-labs/actions/runs/48346007372/job/148453173367 |
| Results | `results/expression-error/3.5.4/` |
| Measured | 2026-12-10 |

**Naming note**: this case surfaces `Referenced node doesn't exist`, an expression that references a node which is not present in the workflow. It is *not* a syntax error inside an expression. A case that produces a genuine expression syntax error is `n8n-expression-syntax-error`.

## 用途

Case `n8n-expression-error` 的最小复现输入。通过 GitHub Actions 固定镜像 tag 执行，
产出可归档的退出码与完整日志（artifact 保留 90 天，run 日志公开）。

## 触发条件

Manual Trigger → Edit Fields（`n8n-nodes-base.set`，typeVersion 3.4）→ 字段 `body` 的表达式引用了
**当前 workflow 中不存在的节点** `HTTP Request`：`={{ $('HTTP Request').item.json.body }}`。
表达式求值阶段会因节点引用失败而报错，执行不会进入节点主逻辑。

## 实测报错原文

```
Referenced node doesn't exist
```

| 项 | 值 |
| --- | --- |
| 错误类型 | `NodeOperationError` |
| `context` | `{"itemIndex":0,"nodeCause":"HTTP Request","descriptionKey":"nodeNotFound","parameter":"assignments"}` |
| 触发节点 | Edit Fields（`n8n-nodes-base.set` v3.4） |
| 表达式 | `={{ $('HTTP Request').item.json.body }}` |
| 栈首行 | `NodeOperationError: Referenced node doesn't exist at ExecuteContext.execute (.../n8n-nodes-base/nodes/Set/v2/manual.mode.ts:243:9)` |
| 出处 | `results/expression-error/3.5.4/exec.log`（run 归档的 `out/exec.log`） |

同日同 run 的附加观察（**不是**本用例的原因，别写进正文）：
`Failed to start Python task runner in internal mode. because Python 3 is missing`——该提示在 `exec.log` 中出现 1 次，属镜像内缺 Python 3 的启动提示。

## 反例设想（看起来会失败，实际不会）

- `={{ $json.order.customer.id.toUpperCase() }}`，输入为空对象 `{}`：**已实测**（n8n 1.123.104，npm install，
  2026-12-08）——执行**成功**，输出 `{"customerId": null}`。深路径缺失不会让执行失败。
  注意这是 1.x 上的读数；3.5.4 上未单独实测。换言之，「表达式没取到值」与「表达式报错」是两件事，正文不得混写。
- 表达式返回 `null` / 空字符串：**未实测**——按设计只是数据为空，不构成报错。

## 结构

2 个节点：Manual Trigger → Edit Fields。无分支、无错误处理、无凭据字段（`credentials` 已清空）。
命名卷跨 step 保留已验证：`list-workflow.log` 显示 `evidExprRepro01|repro-expression-error`，
说明 `import:workflow` 与 `execute --id` 两个一次性容器共用同一 `n8n-data` 卷。
原始日志见 `results/expression-error/3.5.4/`。
