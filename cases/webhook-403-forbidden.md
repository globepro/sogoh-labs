# CI 用例：`webhook-403-forbidden`

> **状态：待 CI 实测。** 本文件在第一次 run 之后才回填实测值；在此之前不得引用任何数字。

| Field | Value |
| --- | --- |
| nginx image | `nginx:1.30.9` |
| Image digest | 待 CI 实测 |
| 403 arm | 待 CI 实测 |
| 200 control arm | 待 CI 实测 |
| Run | 待 CI 实测 |
| Results | `results/webhook-403-forbidden/1.30.9/` |

## 用途

三层链路的最小复现：**发送方 curl → nginx 网关 → nginx 上游**。
用来记录「上游自己对 `/webhook` 返回 403」时，三层各自留下了什么：
发送方收到的状态行与响应体、网关的 access/error 日志、上游的 access 日志，
以及同一请求绕过网关直连上游时的应答。

## 链路

```
sender (curl on the runner host)
  → gateway  nginx, published on 127.0.0.1:18080, proxy_pass http://upstream:80
      → upstream  nginx, on the docker network as "upstream", published on 127.0.0.1:18081
```

两臂之间**只差一个字段**：`cases/webhook-403/upstream-403.conf` 的 `location = /webhook`
是 `deny all;`，`cases/webhook-403/upstream-200.conf` 是 `return 200` JSON（对照）。
镜像、网络、网关配置（`gateway.conf`）、请求体、日志截断方式完全相同。

## 触发条件

`push` 改动 `cases/webhook-403/` 下的文件或本文件即可触发
`.github/workflows/evidence-webhook-403.yml`；镜像以 digest 固定
（`nginx@sha256:…`），digest 与固定值不一致时 job 直接失败。

## 每臂抓取

`cases/webhook-403/run-arm.sh` 对每一臂：

1. 用该臂的 upstream 配置启动 upstream，再用同一个 `gateway.conf` 启动 gateway，
   等两侧 `/healthz` 返回 200；
2. 清空 gateway 与 upstream 的 access/error 日志（本臂只留一次请求）；
3. 用 `request.sh` 发**一次** `POST /webhook`（JSON body），记录状态行、响应头原文、
   响应体原文、耗时与连接信息；
4. 取回 gateway 与 upstream 的 access/error 日志与行数；
5. 日志抓取完成后，再向 `127.0.0.1:18081/webhook` 发一次直连上游的 POST
   （`direct-upstream.*`），不计入上一步的单请求抓取。

## 实测结果

待 CI 实测。

## 反例设想（未实测，仅划边界）

- 网关自己拒绝（如网关配了 `deny` 或未匹配到 `location`）：上游日志应无该请求，状态码可能是 403 或 404。
- 上游进程不存在或端口未监听：那是 502，不是 403。
- 应用层用 token / 签名拒绝：那是另一种响应体，不由这份 nginx 配置产生。
