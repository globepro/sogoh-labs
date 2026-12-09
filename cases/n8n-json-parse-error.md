# CI 用例：`n8n-json-parse-error`

> **状态：已实测（n8n 3.5.4，2026-12-10）。** 下面的结果表与「实测报错原文」逐字取自
> `results/json-parse-error/3.5.4/`，不是设想值。

| Field | Value |
| --- | --- |
| n8n version | 3.5.4 |
| Image digest | `docker.n8n.io/n8nio/n8n@sha256:711ef4abc9c40831af146ee4ee462761af299e24b204d05544f1f95acb325da2` |
| Exit code | 1 |
| Run | https://github.com/globepro/sogoh-labs/actions/runs/48346482806/job/148454874140 |
| Results | `results/json-parse-error/3.5.4/` |
| Measured | 2026-12-10 |

## 用途

Case `n8n-json-parse-error` 的最小复现输入。固定镜像 tag、公开 run 日志、artifact 归档。

## 触发条件

Manual Trigger → Code（`n8n-nodes-base.code`，typeVersion 2，`runOnceForAllItems`）→
第 1 行构造被截断的 JSON 字符串 `'{"order": '`，第 2 行 `JSON.parse(raw)` 抛出 `SyntaxError`。
第 1 行为赋值，第 2 行为真实报错行——这是本用例要验证的行号映射。

## 实测报错原文

```
Unexpected end of JSON input [line 2]
```

| 项 | 值 |
| --- | --- |
| 错误类型 | `WrappedExecutionError` |
| 字段 | `"description":"SyntaxError"`、`"level":"info"`、`"shouldReport":false`、`"lineNumber":2` |
| 触发节点 | Code（`n8n-nodes-base.code` v2，`runOnceForAllItems`） |
| 栈首行 | `WrappedExecutionError: Unexpected end of JSON input [line 2] at throwExecutionError (.../nodes/Code/throw-execution-error.ts:11:9)` |
| 出处 | `results/json-parse-error/3.5.4/exec.log`（run 归档的 `out/exec.log`） |

被测代码（逐字）：

```js
const raw = '{"order": ';
const parsed = JSON.parse(raw);
return [{ json: parsed }];
```

同日同 run 的附加观察（**不是**本用例的原因）：

- `import.log` 中所有迁移均为 `Finished migration`——一次性 CLI 容器方案未再触发 `duplicate column name`。
- `list-workflow.log` 显示 `evidJsonRepro01|repro-json-parse-error`，命名卷跨 step 保留成功。
- `Failed to start Python task runner in internal mode. because Python 3 is missing` 出现 1 次，属镜像内缺 Python 3 的启动提示。

## 反例设想（看起来会失败，实际不会）

- `JSON.parse('123')`、`JSON.parse('null')`、`JSON.parse('[1,2]')`：**未实测**——合法 JSON，按语言规范解析成功；
  **截断/非法**才报错，合法但不是对象不报错。
- HTTP Request 节点把 `Response Format` 设为 JSON、而响应体不是 JSON：**未实测**——按设计报的是 `NodeApiError`
  （服务侧响应问题），不是本用例的 `SyntaxError`；两者在正文中不得混为一谈。

## 结构

2 个节点：Manual Trigger → Code。无分支、无错误处理、无凭据字段（`credentials` 已清空）。
结果表与 digest 见文件顶端；原始日志见 `results/json-parse-error/3.5.4/`。
