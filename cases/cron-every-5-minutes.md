# CI 用例：`cron-every-5-minutes`

> **状态：待 CI 实测。** 本文件在第一次 run 之后才回填实测值；在此之前不得引用任
> 何数字。

| Field | Value |
| --- | --- |
| cronie image | `almalinux:9.5` |
| cronie digest | 待 CI 实测 |
| cronie version | 待 CI 实测 |
| BusyBox image | `alpine:3.20.3` |
| BusyBox digest | 待 CI 实测 |
| `*/5` | 待 CI 实测 |
| `0/5` | 待 CI 实测 |
| `0-59/5` | 待 CI 实测 |
| Run | 待 CI 实测 |
| Results | `results/cron-every-5-minutes/` |

## 用途

「每 5 分钟」的三种分钟字段写法（`*/5`、`0/5`、`0-59/5`）在两种自称 cron 的
守护进程上的实际行为：cronie（Vixie 谱系 `crontab`/`crond`）与 BusyBox `crond`
（Alpine 默认）。同时记录跨整点边界（本地 :55 → :00）时的真实触发行。

## 触发条件

`push` 改动 `cases/cron-every-5-minutes/` 下的文件或本文件即可触发
`.github/workflows/evidence-cron-every-5-minutes.yml`；两个镜像固定 tag，拒绝
`latest`，拉取后记录完整 digest 并以该 digest 启动容器。

## 实测结果

待 CI 实测。

## 反例设想（未实测，仅划边界）

- Quartz / Spring 的 `0/5` 语义与 Vixie 谱系无关：Quartz 文档把 `0/15` 解释为
  「从 0 开始每 15」；在 Vixie 谱系的 `crontab` 上照抄会得到语法错误。
- 平台定时器（GitHub Actions、云端 scheduler）不是本机 `cron(8)`，不得用本用例
  的读数推断它们的调度或延迟。
- 本用例只测分钟字段的步长写法，不测 awk/补丁版 cron 的方言（如 `~` 随机）。
