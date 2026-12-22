# CI 用例：`n8n-401-unauthorized`

> **状态：已实测（n8n 3.5.4，2026-12-22）。** 下面的结果表与「实测报错原文」逐字取自
> `results/n8n-401-unauthorized/3.5.4/`，不是设想值。

| Field | Value |
| --- | --- |
| n8n version | 3.5.4 |
| Image digest | `docker.n8n.io/n8nio/n8n@sha256:711ef4abc9c40831af146ee4ee462761af299e24b204d05544f1f95acb325da2` |
| Exit code | 1 |
| Run | https://github.com/globepro/sogoh-labs/actions/runs/51090577659/job/157759232011 |
| Results | `results/n8n-401-unauthorized/3.5.4/` |
| Measured | 2026-12-22 |

## 用途

最小复现「HTTP Request 节点带着一个被拒绝的 Bearer token 请求 API，得到 HTTP 401 Unauthorized」这一现象，
用于记录 n8n 3.5.4 在 401 上打印的报错原文、错误对象字段与退出码。固定镜像 tag、
一次性容器执行、公开 run 日志与 artifact 归档。

## 触发条件

Manual Trigger → HTTP Request（`n8n-nodes-base.httpRequest`，typeVersion 4.2）→
`GET https://api.github.com/user`，带一个伪造的请求头 `Authorization: Bearer invalid-token-sogoh`。

用例里没有 `credentials` 字段（流水线会拒绝含该字段的文件）；凭据槽位故意为空，token 只写在
header 参数里，且是明确无效的字符串。GitHub 的 API 对无效 Bearer 返回 401
（`{"message":"Bad credentials", ...}`），因此不需要任何真实凭据。

## 实测报错原文

终端首行（用户可见，逐字取自 `exec.log` 第 5–7 行）：

```
Authorization failed - please check your credentials
401 - "{\r\n  \"message\": \"Bad credentials\",\r\n  \"documentation_url\": \"https://docs.github.com/rest\",\r\n  \"status\": \"401\"\r\n}"
AxiosError: Request failed with status code 401
```

`401 - "..."` 里的 `\r\n` 与 `\"` 是 n8n 写入日志时的转义形式：GitHub 返回的 401 响应体本身是
JSON（CRLF 换行），n8n 把整段响应体放进报错消息，错误对象的 `messages` 用同样的转义形式。

CLI 输出框架（逐字）：

```
Execution was NOT successful. See log message for details.
Execution error:
====================================
```

其后是整段错误 JSON；JSON 之后再次打印 `Error executing workflow. See log messages for details.`、
`Execution error:`、`Authorization failed - please check your credentials` 与其 `NodeApiError` 栈，
最后一行仍是 `Authorization failed - please check your credentials`。

错误对象（`resultData.error`，逐字取样）：

| 项 | 值 |
| --- | --- |
| `name` | `NodeApiError` |
| `level` | `warning` |
| `shouldReport` | `true` |
| `description` | `Bad credentials` |
| `httpCode` | `"401"`（字符串，不是数字状态码） |
| `message` | `Authorization failed - please check your credentials` |
| `messages` | 一条：`["401 - \"{\\r\\n  \\\"message\\\": \\\"Bad credentials\\\",\\r\\n  \\\"documentation_url\\\": \\\"https://docs.github.com/rest\\\",\\r\\n  \\\"status\\\": \\\"401\\\"\\r\\n}\""]` |
| `context.itemIndex` | `0` |
| `context.request.method` | `GET` |
| `context.request.uri` | `https://api.github.com/user` |
| `context.request.headers.authorization` | `**hidden**`（n8n 在请求上下文中隐去 header 值；伪 token 只出现在 `node.parameters.headerParameters` 里） |
| 栈首行 | `NodeApiError: Authorization failed - please check your credentials`，首帧 `at ExecuteContext.execute (.../nodes/HttpRequest/V3/HttpRequestV3.node.ts:915:16)` |
| 执行状态 | `status: "error"`、`mode: "cli"`、`storedAt: "db"` |
| 执行时间 | `startedAt: 2026-12-22T15:05:55.113Z`、`stoppedAt: 2026-12-22T15:05:55.224Z` |
| 节点级 | `runData["HTTP Request"][0].executionStatus: "error"`，`runData["Manual Trigger"][0].executionStatus: "success"` |
| 出处 | `results/n8n-401-unauthorized/3.5.4/exec.log` |

同日同 run 的附加观察（**不是**本用例的原因）：

- `import.log` 中所有迁移均为 `Finished migration`，结尾 `Successfully imported 1 workflow.`——一次性 CLI 容器方案未触发 `duplicate column name`。
- `list-workflow.log` 输出 `evid401Unauth01|repro-401-unauthorized`（workflow 已导入，id 与 JSON 顶层一致）。
- 启动横幅包含 `n8n Task Broker ready on 127.0.0.1, port 5679` 与 `Failed to start Python task runner in internal mode. because Python 3 is missing from this system.`，与 401 无关。

## 反例设想（看起来会失败，实际不会）

> 本节四条是**未在本 run 实测**的对照设想，只用于划清主用例的边界。本 run 只跑了带无效
> `Bearer invalid-token-sogoh` 的 `GET https://api.github.com/user`；实测结果与主用例预期一致
> （HTTP 401、`Bad credentials`、退出码 1），下面四条均无本 run 的实测记录，正文不得把设想写成实测。

- 同一个请求不带 `Authorization` 头：状态码仍是 401，但响应体不是 `Bad credentials`，而是
  `Requires authentication`——两种 401 的成因不同，正文不得混为一谈。
- 把 URL 换成返回 401 但无响应体的端点（如 `httpbin.org/status/401`）：n8n 的报错会少掉正文片段，
  说明「报错原文里能看到服务端的 message」这件事取决于响应体，而不是状态码本身。
- 请求一个不存在的主机名：报 `ENOTFOUND`，不是 401——连接都没建立，与认证无关。
- 用 200 端点再加错误 header：请求会成功（200），证明「带着一个 header」不等于「被拒绝」，
  401 只能在服务端确实校验了凭据的端点上复现。

## 结构

2 个节点：Manual Trigger → HTTP Request。无分支、无错误处理、无凭据字段。
