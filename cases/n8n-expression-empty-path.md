# CI 用例：`n8n-expression-empty-path`

> **状态：未实测。** 结果表全部为 `待 CI 实测`；下表不含任何设想值，首次 run 后回填。

| Field | Value |
| --- | --- |
| n8n version | 3.5.4 |
| Image digest | 待 CI 实测 |
| Exit code | 待 CI 实测 |
| Run | 待 CI 实测 |
| Results | 待 CI 实测（预期 `results/expression-empty-path/3.5.4/`） |
| Measured | 待 CI 实测 |

## Purpose

Control case: a syntactically valid expression that reads a deep path from a missing field. It is expected to succeed, not fail. This exists so that the "missing value does not throw" claim in the site's expression-error page is backed by a measurement on the same n8n version as the failing cases.

## Expected outcome

Exit code 0. The edit field resolves to null or empty; the run completes.

## 结果

| Field | Value |
| --- | --- |
| n8n version | 3.5.4 |
| Image digest | 待 CI 实测 |
| Exit code | 待 CI 实测 |
| 输出 `customerId` | 待 CI 实测（预期 `null` 或空） |
| 报错原文 | 待 CI 实测（预期无） |
| Run | 待 CI 实测 |
| Results | 待 CI 实测 |
| Measured | 待 CI 实测 |

## If this case fails

If the exit code is 1, the claim "missing values don't throw" is wrong on this version and the site page must not be published until this is resolved.

## Contrast

与 `n8n-expression-error`（`Referenced node doesn't exist`）和 `n8n-expression-syntax-error`（`invalid syntax`）的区别一句话：前者引用不存在的**节点**会报错，后者**语法**不合法会报错，本 case 只是**数据**取不到，不报错。

## 触发条件

Manual Trigger → Edit Fields（`n8n-nodes-base.set`，typeVersion 3.4），字段 `customerId` 的表达式为
`={{ $json.order.customer.id.toUpperCase() }}`。表达式语法合法，但 Manual Trigger 不产出带 `order` 的
item，`$json.order` 取不到值——按设计求值结果为 `null`/空，不抛错。

## 结构

2 个节点：Manual Trigger → Edit Fields。无分支、无错误处理、无凭据字段（`credentials` 已清空）。
顶层 `id` = `evidExprEmptyPath01`，`name` = `repro-expression-empty-path`；CI 触发时 `case_name` 用
`expression-empty-path`，与 `results/` 下既有的 `expression-error`、`expression-syntax-error`、
`json-parse-error` 命名一致。
