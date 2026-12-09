# CI 用例：`n8n-expression-empty-path`

> **状态：已实测（n8n 3.5.4，2026-12-10）。** 结果表与输出逐字取自
> `results/empty-path/3.5.4/`，不是设想值。

| Field | Value |
| --- | --- |
| n8n version | 3.5.4 |
| Image digest | `docker.n8n.io/n8nio/n8n@sha256:711ef4abc9c40831af146ee4ee462761af299e24b204d05544f1f95acb325da2` |
| Exit code | 0 |
| Run | https://github.com/globepro/sogoh-labs/actions/runs/48351702920/job/148473752700 |
| Results | `results/empty-path/3.5.4/` |
| Measured | 2026-12-10 |

## Purpose

Control case: a syntactically valid expression that reads a deep path from a missing field. It is expected to succeed, not fail. This exists so that the "missing value does not throw" claim in the site's expression-error page is backed by a measurement on the same n8n version as the failing cases.

## Expected outcome

Exit code 0. The edit field resolves to null or empty; the run completes.

## 结果

| Field | Value |
| --- | --- |
| n8n version | 3.5.4 |
| Image digest | `docker.n8n.io/n8nio/n8n@sha256:711ef4abc9c40831af146ee4ee462761af299e24b204d05544f1f95acb325da2` |
| Exit code | 0 |
| 输出 `customerId` | `null`（`{"customerId": null}`） |
| 报错原文 | 无（无任何报错对象） |
| `status` / `finished` | `success` / `true` |
| 节点执行 | `Manual Trigger` → `Edit Fields`，两者 `executionStatus: success`；`Edit Fields` `executionTime: 16` |
| 执行耗时 | `startedAt 2026-12-09T16:39:55.461Z` → `stoppedAt 2026-12-09T16:39:55.485Z`（约 24ms，UTC） |
| Run | https://github.com/globepro/sogoh-labs/actions/runs/48351702920/job/148473752700 |
| Results | `results/empty-path/3.5.4/` |
| Measured | 2026-12-10 |

同日同 run 的附加观察（**不是**本用例的原因）：

- `exec.log` 中出现 1 次 `Failed to start Python task runner in internal mode. because Python 3 is missing from this system`，属镜像内缺 Python 3 的启动提示，与表达式求值无关。
- 输入 item 为 `{"json": {}}`（Manual Trigger 不产出 `order`），`Edit Fields` 仍执行成功并写出 `{"customerId": null}`。

## If this case fails

本次已通过（exit code 0）；若未来 n8n 版本改变「取空值是否抛错」的行为，此条生效：退出码为 1 时，说明「缺失值不抛错」在该版本不成立，站点页面必须暂停发布，直到该现象重新取证并改写。

## Contrast

与 `n8n-expression-error`（`Referenced node doesn't exist`）和 `n8n-expression-syntax-error`（`invalid syntax`）的区别一句话：前者引用不存在的**节点**会报错，后者**语法**不合法会报错，本 case 只是**数据**取不到，不报错。

## 触发条件

Manual Trigger → Edit Fields（`n8n-nodes-base.set`，typeVersion 3.4），字段 `customerId` 的表达式为
`={{ $json.order.customer.id.toUpperCase() }}`。表达式语法合法，但 Manual Trigger 不产出带 `order` 的
item，`$json.order` 取不到值——按设计求值结果为 `null`/空，不抛错。

## 结构

2 个节点：Manual Trigger → Edit Fields。无分支、无错误处理、无凭据字段（`credentials` 已清空）。
顶层 `id` = `evidExprEmptyPath01`，`name` = `repro-expression-empty-path`；CI 触发时 `case_name` 传
`empty-path`（本次实测即用此值，因此结果落在 `results/empty-path/3.5.4/`）。复现时须用同一 `case_name`，
否则结果目录名不同；`expect_exit` 必须为 `zero`。
