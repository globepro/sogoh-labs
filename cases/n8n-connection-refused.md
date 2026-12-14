# CI 用例：`n8n-connection-refused`

> **状态：已实测（n8n 3.5.4，2026-12-14）。** 下面的结果表与「实测报错原文」逐字取自
> `results/n8n-connection-refused/3.5.4/`，不是设想值。

| Field | Value |
| --- | --- |
| n8n version | 3.5.4 |
| Image digest | `docker.n8n.io/n8nio/n8n@sha256:711ef4abc9c40831af146ee4ee462761af299e24b204d05544f1f95acb325da2` |
| Exit code | 1 |
| Run | https://github.com/globepro/sogoh-labs/actions/runs/49228388129/job/151446186581 |
| Results | `results/n8n-connection-refused/3.5.4/` |
| Measured | 2026-12-14 |

## 用途

最小复现「容器内 n8n 请求 `http://localhost:3000` 得到 ECONNREFUSED」这一现象。
固定镜像 tag、一次性容器执行、公开 run 日志与 artifact 归档。

## 触发条件

Manual Trigger → HTTP Request（`n8n-nodes-base.httpRequest`，typeVersion 4.2）→
`GET http://localhost:3000/`。容器内 `localhost` 指向容器自身，没有任何进程监听 3000 端口，
因此连接在 TCP 层被拒绝，不会返回 HTTP 响应。

## 实测报错原文

终端首行（用户可见）：

```
The service refused the connection - perhaps it is offline
connect ECONNREFUSED ::1:3000
```

错误对象（`resultData.error`，逐字取样）：

| 项 | 值 |
| --- | --- |
| `name` | `NodeApiError` |
| `level` | `warning` |
| `shouldReport` | `true` |
| `httpCode` | `"ECONNREFUSED"`（字符串，不是数字状态码） |
| `messages` | `["connect ECONNREFUSED ::1:3000", "connect ECONNREFUSED ::1:3000"]`（同一句出现两次） |
| `message` | `The service refused the connection - perhaps it is offline` |
| `context.request.uri` | `http://localhost:3000/` |
| `context.request.method` | `GET` |
| 栈首行 | `NodeApiError: ... at ExecuteContext.execute (.../HttpRequest/V3/HttpRequestV3.node.ts:915:16)` |
| 执行状态 | `status: "error"`、`mode: "cli"` |
| 出处 | `results/n8n-connection-refused/3.5.4/exec.log` |

注意 `::1`：Node.js 先解析到 IPv6 回环地址，再回落到 `127.0.0.1`；两者都在容器自己的网络命名空间内。

同日同 run 的附加观察（**不是**本用例的原因）：

- `import.log` 中所有迁移均为 `Finished migration`——一次性 CLI 容器方案未触发 `duplicate column name`。
- 启动横幅包含 `n8n Task Broker ready on 127.0.0.1, port 5679`；5679 在监听，3000 没有。
- `Failed to start Python task runner in internal mode. because Python 3 is missing` 出现 1 次，
  属镜像内缺 Python 3 的启动提示，与连接失败无关。

## 反例设想（看起来会失败，实际不会）

- 同一个 URL 在**宿主机**上跑：宿主机若在 3000 端口有服务，请求成功；本用例不覆盖该路径。
- 把 URL 换成容器内已在监听的端口（如 n8n 自己的 task broker `127.0.0.1:5679`）：连接建立，
  会返回 HTTP 层结果而非 `ECONNREFUSED`。两者在正文中不得混为一谈。
- `http://host.docker.internal:3000` 在 Docker Desktop（macOS/Windows）可用，在 Linux CI runner
  上默认不可用——本用例不依赖它，只记录 `localhost` 的必然失败。
- 把 `localhost` 换成公网域名：DNS 失败会报 `ENOTFOUND`，不是本用例的 `ECONNREFUSED`。

## 结构

2 个节点：Manual Trigger → HTTP Request。无分支、无错误处理、无凭据字段。
