# CI 用例：`n8n-expression-error`

> **状态：未在真实 n8n 上跑通。** 本用例由 CI 流水线 `.github/workflows/evidence-n8n.yml` 首次运行后才算取证；
> 在此之前，「预期报错原文」一律保持 `待 CI 实测`，不得引用、不得据此写正文。

## 用途

Case `n8n-expression-error` 的最小复现输入。通过 GitHub Actions 固定镜像 tag 执行，
产出可归档的退出码与完整日志（artifact 保留 90 天，run 日志公开）。

## 触发条件

Manual Trigger → Edit Fields（`n8n-nodes-base.set`，typeVersion 3.4）→ 字段 `body` 的表达式引用了
**当前 workflow 中不存在的节点** `HTTP Request`：`={{ $('HTTP Request').item.json.body }}`。
表达式求值阶段会因节点引用失败而报错，执行不会进入节点主逻辑。

## 预期报错原文

**待 CI 实测。**

（此前在本机的对照测量只覆盖「深路径 + 方法调用」这一类表达式，
结果为**成功**，不能外推到本用例；3.5.4 上的实际文案以首次 run 的 `out/exec.log` 为准。）

## 反例设想（看起来会失败，实际不会）

- `={{ $json.order.customer.id.toUpperCase() }}`，输入为空对象 `{}`：n8n 1.123.104 实测**执行成功**，
  输出 `{"customerId": null}`。深路径缺失不会让执行失败（measured on n8n 1.123.104 (npm install), 2026-12-08）。
  换言之，「表达式没取到值」与「表达式报错」是两件事，正文不得混写。
- 表达式返回 `null` / 空字符串：不是错误，只是数据为空。

## 结构

2 个节点：Manual Trigger → Edit Fields。无分支、无错误处理、无凭据字段（`credentials` 已清空）。
首次 CI run 后需回填本节上方的「预期报错原文」，并注明镜像 tag 与 digest。
