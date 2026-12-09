# CI 用例：`n8n-expression-syntax-error`

> **状态：未实测。** workflow JSON 已入库，但**尚未在 CI 上跑过**。
> 「预期报错原文」保持 `待 CI 实测`，不得引用、不得据此写正文，也不得从 `n8n-expression-error`
> 的 `Referenced node doesn't exist` 外推——那是节点引用错误，不是解析错误。

| Field | Value |
| --- | --- |
| n8n version | 3.5.4（目标镜像；待实测确认） |
| Image digest | 待 CI 实测 |
| Exit code | 待 CI 实测 |
| Run | 待 CI 实测 |
| Results | `results/expression-syntax-error/3.5.4/`（首次 run 后生成，当前不存在） |
| Measured | 待 CI 实测（用例建立于 2026-12-10） |

## 用途

This case exists to compare the parser-level error text against the runtime node-reference error in n8n-expression-error.

## 触发条件

Manual Trigger → Edit Fields（`n8n-nodes-base.set`，typeVersion 3.4），字段 `customerName` 的表达式是
一个未闭合的函数调用：`={{ $json.order.customer.name.toUpperCase( }}`。括号少一个 `)`，这个字符串
本身就不是合法表达式，与输入数据无关；Manual Trigger 不产出 item，执行不需要任何前置数据。

## 预期报错原文

**待 CI 实测。**

3.5.4 上的实际文案以首次 run 的 `out/exec.log` 原文回填。在此之前任何关于「报的是语法错误还是别的」
的说法都是推测，不得引用。

## 所选畸形写法与理由

选的是 `={{ $json.order.customer.name.toUpperCase( }}`（右下角少一个 `)`），没有采用 `={{ 1 + }}`
或未配对的 `[`。理由三条：

1. **不依赖具体解析器实现**：未配对的括号在任何表达式语法下都非法，不押注某个解析器对「尾部二元运算符」
   或「未配对方括号」的处理差异（不同实现可能把后者当成字面字符）。
2. **最像真实手误**：读者从别处复制一段 `toUpperCase()` 调用时被截断，就长这样；它对应的报错文本对目标查询
   `n8n expression error` 最有代表性。
3. **不引入第二个变量**：`$json.order.customer.name` 只是被解析的字符串内容，解析阶段用不到运行时数据，
   因此不会和「深路径取不到值」这另一类现象混在一起。

## 反例设想（看起来会失败，实际不会）

- 表达式**合法**、但运行时值为 `undefined`：`={{ $json.order.customer.name }}` 在空输入下不报错。**未实测**
  （`n8n-expression-error` 的反例段有 1.123.104 的同类读数，但那是 1.x、npm 安装，本 case 不沿用）。
- 表达式**语法合法**、但引用了不存在的节点：`={{ $('Missing').item.json.x }}` → 报 `Referenced node doesn't exist`。
  这一条**已在 3.5.4 实测**，但它属于 `n8n-expression-error`，不是本用例的观测对象。
- `={{ 1 + }}`、`={{ $json['a' }}` 这两种变形**未做对照测量**，不得声称它们与所选写法产生同一文案。

## 结构

2 个节点：Manual Trigger → Edit Fields。无分支、无错误处理、无凭据字段（`credentials` 已清空）。
顶层 `id` = `evidExprSyntax01`，`name` = `repro-expression-syntax-error`；CI 触发时 `case_name` 用
`expression-syntax-error`，与 `results/` 下既有的 `expression-error`、`json-parse-error` 命名一致。
