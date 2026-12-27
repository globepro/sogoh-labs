# CI 用例：`webhook-504-timeout`

> **状态：待 CI 实测。** 本文件在第一次 run 之后才回填实测值；在此之前不得引用任何数字。

| Field | Value |
| --- | --- |
| nginx image | `nginx:1.30.9` |
| nginx digest | 待 CI 实测 |
| busybox image | `busybox:1.36.1` |
| busybox digest | 待 CI 实测 |
| 504 arm | 待 CI 实测 |
| 200 control arm | 待 CI 实测 |
| Run | 待 CI 实测 |
| Results | `results/webhook-504-timeout/1.30.9/` |

## 用途

三层链路的最小复现：**发送方 curl → nginx 网关 → 上游**，测「网关等过了自己的
`proxy_read_timeout`」时两层各自留下什么。用来记录：调用方看到的 504、网关
access/error 日志里的超时行、以及上游其实收到了请求这件事。

## 链路

```
sender (curl on the runner host)
  → gateway  nginx, published on 127.0.0.1:18080, proxy_pass http://upstream:80
      proxy_read_timeout 2s; proxy_next_upstream off
      → upstream  docker network "upstream":80
                  arm 504 = busybox `nc -l -p 80`，接受连接但不回包
                  arm 200 = 同一 pinned nginx 镜像，`return 200` JSON
```

两臂的 `gateway.conf` 完全一致（含 `proxy_read_timeout 2s`），只有上游不同。
`2s` 是为了让一臂在几秒内跑完；生产默认是 60 s，机制相同。

## 触发条件

`push` 改动 `cases/webhook-504/` 下的文件或本文件即可触发
`.github/workflows/evidence-webhook-504.yml`；nginx 镜像以 digest 固定
（`nginx@sha256:…`），digest 与固定值不一致时 job 直接失败；busybox 固定 tag
`1.36.1`，拒绝 `latest`，拉取后把 digest 记进 results 并以该 digest 运行。

## 每臂抓取

`cases/webhook-504/run-arm.sh` 对每一臂：

1. 起上游（`504` 臂 = busybox 静默监听；`200` 臂 = nginx 返回 200），等它就绪；
2. 用同一个 `gateway.conf` 起 gateway，等 `/healthz` 返回 200；
3. 清空可清空的日志（`504` 臂的上游没有日志，改抓它收到的原始字节）；
4. 用 `request.sh` 发**一次** `POST /webhook`（JSON body），记录状态行、响应头原文、
   响应体原文、耗时与连接信息；
5. 取回 gateway 日志与行数；`200` 臂取 upstream 的 access/error 日志，`504` 臂取
   `upstream-received.txt`（上游收到的原文）与字节数。

## 实测结果

待 CI 实测。

## 反例设想（未实测，仅划边界）

- 上游端口没人监听：那是 502（见 `webhook-502`），不是 504。
- 上游回包慢于 2 s 但最终回包：网关仍会写 504，但上游 access 日志里会有一条已完成的 200；「上游完全不回包」才会出现上游无 access 行、只剩收到请求的字节。
- 调用方自己设了更短的超时：调用方先断开，状态码由调用方决定（常见 499 口径），不是网关给的 504。
