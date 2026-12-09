# CI 用例：`n8n-json-parse-error`

> **状态：未在 n8n 3.5.4 上跑通。** 本用例由 CI 流水线 `.github/workflows/evidence-n8n.yml` 首次运行后才算取证；
> 在此之前，「预期报错原文」保持 `待 CI 实测`，不得引用、不得据此写正文。

## 用途

Case `n8n-json-parse-error` 的最小复现输入。固定镜像 tag、公开 run 日志、artifact 归档。

## 触发条件

Manual Trigger → Code（`n8n-nodes-base.code`，typeVersion 2，`runOnceForAllItems`）→
第 1 行构造被截断的 JSON 字符串 `'{"order": '`，第 2 行 `JSON.parse(raw)` 抛出 `SyntaxError`。
第 1 行为赋值，第 2 行为真实报错行——这是本用例要验证的行号映射。

## 预期报错原文

**待 CI 实测。**

参考（仅作对照，不作 3.5.4 的证据）：n8n **1.123.104** 上同一段代码实测为
`SyntaxError` / `Unexpected end of JSON input [line 2]`
（measured on n8n 1.123.104 (npm install), 2026-12-08）。3.5.4 是否同文案，以首次 CI run 的
`out/exec.log` 原文回填，不得沿用。

## 反例设想（看起来会失败，实际不会）

- `JSON.parse('123')`、`JSON.parse('null')`、`JSON.parse('[1,2]')`：合法 JSON，解析成功。**截断/非法**才报错，
  合法但不是对象不报错。
- HTTP Request 节点把 `Response Format` 设为 JSON、而响应体不是 JSON：报的是 `NodeApiError`
  （服务侧响应问题），不是本用例的 `SyntaxError`；两者在正文中不得混为一谈。

## 结构

2 个节点：Manual Trigger → Code。无分支、无错误处理、无凭据字段（`credentials` 已清空）。
首次 CI run 后需回填「预期报错原文」，并注明镜像 tag 与 digest。
