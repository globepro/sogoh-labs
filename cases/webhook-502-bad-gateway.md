# CI 用例：`webhook-502-bad-gateway`

> **状态：待 CI 实测。** 本文件在第一次 run 之后才回填实测值；在此之前不得引用任何数字。

| Field | Value |
| --- | --- |
| nginx image | `nginx:1.30.9` |
| Image digest | 待 CI 实测 |
| 502 arm | 待 CI 实测 |
| 200 control arm | 待 CI 实测 |
| Run | 待 CI 实测 |
| Results | `results/webhook-502-bad-gateway/1.30.9/` |

## 用途

三层链路的最小复现：**发送方 curl → nginx 网关 → nginx 上游**。
用来记录「网关把请求转给一个没人监听的上游端口」时，三层各自留下了什么：
发送方收到的状态行与响应体、网关的 access/error 日志、上游的 access 日志。

## 链路

```
sender (curl on the runner host)
  → gateway  nginx, published on 127.0.0.1:18080, proxy_pass http://upstream:<port>
      → upstream  nginx, on the docker network as "upstream", answers 200 on /webhook
```

两臂之间**只差一个字段**：`cases/webhook-502/gateway-502.conf` 的 `proxy_pass` 指向
`upstream:9999`（容器里没有任何进程监听），`cases/webhook-502/gateway-200.conf` 指向
`upstream:80`（对照）。镜像、网络、upstream 配置、请求体、日志截断方式完全相同。

## 触发条件

`push` 改动 `cases/webhook-502/` 下的文件或本文件即可触发
`.github/workflows/evidence-webhook-502.yml`；镜像以 digest 固定
（`nginx@sha256:…`），digest 与固定值不一致时 job 直接失败。

## 每臂抓取

`cases/webhook-502/run-arm.sh` 对每一臂：

1. 换用该臂的 gateway 配置，等 `/healthz` 返回 200；
2. 清空 gateway 与 upstream 的 access/error 日志（本臂只留一次请求）；
3. 用 `request.sh` 发**一次** `POST /webhook`（JSON body），记录状态行、响应头原文、
   响应体原文、耗时与连接信息；
4. 取回 gateway 与 upstream 的 access/error 日志与行数。

## 实测结果

待 CI 实测。

## 反例设想（未实测，仅划边界）

- 上游进程完全不存在（容器名解析失败而不是端口拒绝）：那会是另一种错误串。
- 请求发到网关但没有 `location` 匹配：返回 404，不经过上游。
- 发送方自己把超时设得比网关短：那是 504 / 客户端超时，不是 502。
