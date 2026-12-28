# sogoh-labs

Public reproduction lab for [sogoh.com](https://www.sogoh.com). This repository exists so that error-reproduction claims on the site can be checked by anyone.

## What is here

- `cases/` — minimal n8n workflow JSON files, one per error case. No credentials, no business logic. The webhook cases live in `cases/webhook-403/`, `cases/webhook-502/` and `cases/webhook-504/` (nginx/busybox configs + `run-arm.sh`), with a matching `cases/webhook-*-*.md` note each.
- `.github/workflows/evidence-n8n.yml` — a manually triggered pipeline that runs a pinned n8n image in Docker one-shot containers, imports a case, runs it, and records the outcome.
- `results/` — committed output of every run: image digest, `n8n --version` output, exit code, command logs.

## How to reproduce

1. Fork this repository.
2. Actions → **Evidence — n8n error reproduction** → Run workflow.
3. Fill `image_tag` (must be a pinned version such as `3.5.4`, `latest` is rejected), `workflow_file` (e.g. `cases/n8n-expression-error.json`), `case_name`. Set `expect_exit` to `"nonzero"` for error cases and `"zero"` for control cases (such as `n8n-expression-empty-path`); the summary and the job status both follow that choice.
4. Read the job summary, then `results/<case_name>/<image_tag>/`.

A non-zero exit code is the expected outcome for most cases: it documents that the error does happen. The workflow reports those runs as successful and says so in the summary.

## Cases

One case = one minimal workflow + one Markdown note holding the measured error text. Per case: the measured status on n8n 3.5.4, the committed result path, and the single error string the case is known to produce.

| Case | Status on 3.5.4 | Known error text | Results |
| --- | --- | --- | --- |
| [`n8n-expression-error`](cases/n8n-expression-error.md) | **Measured** — run #3, exit code 1 | `Referenced node doesn't exist` | `results/expression-error/3.5.4/` |
| [`n8n-json-parse-error`](cases/n8n-json-parse-error.md) | **Measured** — run #4, exit code 1 | `Unexpected end of JSON input [line 2]` | `results/json-parse-error/3.5.4/` |
| [`n8n-expression-syntax-error`](cases/n8n-expression-syntax-error.md) | **Measured** — run #5, exit code 1 | `invalid syntax` | `results/expression-syntax-error/3.5.4/` |
| [`n8n-expression-empty-path`](cases/n8n-expression-empty-path.md) | **Measured 2026-12-10** — exit code 0, output `customerId: null` | *(none — succeeded)* | `results/empty-path/3.5.4/` |
| [`n8n-connection-refused`](cases/n8n-connection-refused.md) | **Measured 2026-12-14** — run #6, exit code 1 | `The service refused the connection - perhaps it is offline` | `results/n8n-connection-refused/3.5.4/` |
| [`n8n-401-unauthorized`](cases/n8n-401-unauthorized.md) | **Measured 2026-12-22** — run #8, exit code 1 | `Authorization failed - please check your credentials` | `results/n8n-401-unauthorized/3.5.4/` |

### Webhook cases (sender → nginx gateway → upstream)

These cases run in dedicated workflows (`Evidence — webhook 403/502/504`), each pinned by digest (`nginx:1.30.9`, digest `3365b081…`; the 504 case also pins `busybox:1.36.1`, digest `73aaf090…`). One arm reproduces the failure, the paired arm is a 200 control; both are one `curl` POST to `127.0.0.1:18080/webhook` through the same gateway config. The 504 case uses `proxy_read_timeout 2s` (nginx's default is 60s) and `proxy_next_upstream off` on purpose so one arm finishes in seconds and the case measures the timeout itself.

| Case | Status on nginx 1.30.9 | Known reading | Results |
| --- | --- | --- | --- |
| [`webhook-502-bad-gateway`](cases/webhook-502-bad-gateway.md) | **Measured 2026-12-24** — run #3, both arms success | `HTTP/1.1 502 Bad Gateway`, 157 B `text/html` (`proxy_pass` → `upstream:9999` with no listener; control `upstream:80` → 200, 37 B JSON) | `results/webhook-502-bad-gateway/1.30.9/` |
| [`webhook-403-forbidden`](cases/webhook-403-forbidden.md) | **Measured 2026-12-25** — run #1, both arms success | `HTTP/1.1 403 Forbidden`, 153 B; upstream error log `access forbidden by rule` (control `return 200` → 200, 37 B JSON) | `results/webhook-403-forbidden/1.30.9/` |
| [`webhook-504-timeout`](cases/webhook-504-timeout.md) | **Measured 2026-12-27** — run #4, both arms success | `HTTP/1.1 504 Gateway Time-out`, 167 B; gateway error log `upstream timed out (110: Connection timed out) while reading response header from upstream` (control nginx upstream → 200, 37 B JSON) | `results/webhook-504-timeout/1.30.9/` |

The control case passed on 3.5.4 (exit code 0, `customerId: null`), which is what makes the "missing deep path does not throw" claim in the site article a measured fact on the same version as the failing cases rather than an assumption.

`n8n-expression-empty-path` is a control case: it is expected to succeed and exists to falsify the intuition that a missing value inside an expression throws.

All four failing cases ran on n8n `3.5.4`, image digest `711ef4ab…`, exit code 1. The same user-visible problem ("my expression broke") produces three different error objects; two are reported to error workflows, one is not.

| Case | Error text | Error type | `level` | `shouldReport` |
| --- | --- | --- | --- | --- |
| `n8n-expression-error` | `Referenced node doesn't exist` | `NodeOperationError` | `warning` | **true** |
| `n8n-expression-syntax-error` | `invalid syntax` | `NodeOperationError` | `warning` | **true** |
| `n8n-json-parse-error` | `Unexpected end of JSON input [line 2]` | `WrappedExecutionError` | `info` | **false** |

Three caveats worth stating up front:

- `n8n-expression-error` fails on a *node reference*, not on expression syntax. The error string says so (`nodeCause: HTTP Request`, `descriptionKey: nodeNotFound`). Do not cite it as evidence of an expression syntax error.
- `n8n-expression-syntax-error` is the case for a genuine parse-level failure. It produces `invalid syntax`; like the reference error it is a `NodeOperationError` with `shouldReport: true`, so the two are told apart by message and `context`, not by error type.
- A run with exit code 0 on a control case is the expected result; pass `expect_exit=zero` so the summary and job status reflect that.

## Rules

- Pinned image tags only. A floating tag makes a result unreproducible.
- No credentials in any case file; the pipeline rejects files containing a `credentials` field.
- A run standing behind a site claim is linked from that page. If you cannot reproduce a result, open an issue.
- The workflow also has a scoped `push` trigger on `cases/*.json` (any case JSON changed on `main`) so the pinned pipeline can produce evidence where no dispatch token is available. It derives `case_name` from the changed file, runs with `image_tag=3.5.4` and `expect_exit=nonzero`; control cases still require a manual dispatch with `expect_exit=zero`.

## Known incidents

- **2026-12-10 — runs #1 and #2 failed before reaching the case.** The pipeline started the n8n server and then ran `import:workflow` via `docker exec` while the server was still running database migrations. Both processes touched the same SQLite file and one migration ran twice: `SQLITE_ERROR: duplicate column name: createdAt` (run #1) and `storedAt` (run #2). The results from those runs were removed because they documented a flaw in the pipeline, not in the case under test. The pipeline now runs every CLI command in its own one-shot container and never starts the server. The fix worked: runs #3, #4 and #5 each completed the full sequence and captured their case with exit code 1.

## Licence

MIT for the scripts and case files. Logs and outputs are published as-is.
