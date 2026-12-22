# CI 用例：`n8n-401-unauthorized`

> **状态：待 CI 实测。** 结果表与「实测报错原文」在 run 跑完之后用 `results/n8n-401-unauthorized/3.5.4/` 的原文回填，不写设想值。

| Field | Value |
| --- | --- |
| n8n version | 待 CI 实测 |
| Image digest | 待 CI 实测 |
| Exit code | 待 CI 实测 |
| Run | 待 CI 实测 |
| Results | 待 CI 实测 |
| Measured | 待 CI 实测 |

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

待 CI 实测（见 `results/n8n-401-unauthorized/3.5.4/exec.log`）。

## 反例设想（看起来会失败，实际不会）

- 同一个请求不带 `Authorization` 头：状态码仍是 401，但响应体不是 `Bad credentials`，而是
  `Requires authentication`——两种 401 的成因不同，正文不得混为一谈。
- 把 URL 换成返回 401 但无响应体的端点（如 `httpbin.org/status/401`）：n8n 的报错会少掉正文片段，
  说明「报错原文里能看到服务端的 message」这件事取决于响应体，而不是状态码本身。
- 请求一个不存在的主机名：报 `ENOTFOUND`，不是 401——连接都没建立，与认证无关。
- 用 200 端点再加错误 header：请求会成功（200），证明「带着一个 header」不等于「被拒绝」，
  401 只能在服务端确实校验了凭据的端点上复现。

## 结构

2 个节点：Manual Trigger → HTTP Request。无分支、无错误处理、无凭据字段。
