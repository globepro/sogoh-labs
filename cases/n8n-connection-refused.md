# CI 用例：`n8n-connection-refused`

> **状态：待 CI 实测。** 结果表与「实测报错原文」在 run 结束后从 `results/n8n-connection-refused/3.5.4/`
> 逐字回填；在此之前本文不得引用任何错误文本。

| Field | Value |
| --- | --- |
| n8n version | 待实测 |
| Image digest | 待实测 |
| Exit code | 待实测 |
| Run | 待实测 |
| Results | `results/n8n-connection-refused/3.5.4/` |
| Measured | 待实测 |

## 用途

最小复现「容器内 n8n 请求 `http://localhost:3000` 得到 ECONNREFUSED」这一现象。
固定镜像 tag、一次性容器执行、公开 run 日志与 artifact 归档。

## 触发条件

Manual Trigger → HTTP Request（`n8n-nodes-base.httpRequest`，typeVersion 4.2）→
`GET http://localhost:3000/`。容器内 `localhost` 指向容器自身，没有任何进程监听 3000 端口，
因此连接在 TCP 层被拒绝，不会返回 HTTP 响应。

## 实测报错原文

```
待 CI 实测
```

## 反例设想（看起来会失败，实际不会）

- 同一个 URL 在**宿主机**上跑：宿主机若在 3000 端口有服务，请求成功；本用例不覆盖该路径。
- 把 URL 换成容器内已在监听的端口（如 n8n 自己的 task broker `127.0.0.1:5679`）：连接建立，
  可能返回 HTTP 错误而非 `ECONNREFUSED`。两者在正文中不得混为一谈。
- `http://host.docker.internal:3000` 在 Docker Desktop（macOS/Windows）可用，在 Linux CI runner
  上默认不可用——本用例不依赖它，只记录 `localhost` 的必然失败。

## 结构

2 个节点：Manual Trigger → HTTP Request。无分支、无错误处理、无凭据字段。
