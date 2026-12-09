# sogoh-labs

Public reproduction lab for [sogoh.com](https://www.sogoh.com). This repository exists so that error-reproduction claims on the site can be checked by anyone.

## What is here

- `cases/` — minimal n8n workflow JSON files, one per error case. No credentials, no business logic.
- `.github/workflows/evidence-n8n.yml` — a manually triggered pipeline that runs a pinned n8n image in Docker one-shot containers, imports a case, runs it, and records the outcome.
- `results/` — committed output of every run: image digest, `n8n --version` output, exit code, command logs.

## How to reproduce

1. Fork this repository.
2. Actions → **Evidence — n8n error reproduction** → Run workflow.
3. Fill `image_tag` (must be a pinned version such as `3.5.4`, `latest` is rejected), `workflow_file` (e.g. `cases/n8n-expression-error.json`), `case_name`.
4. Read the job summary, then `results/<case_name>/<image_tag>/`.

A non-zero exit code is the expected outcome for most cases: it documents that the error does happen. The workflow reports those runs as successful and says so in the summary.

## Rules

- Pinned image tags only. A floating tag makes a result unreproducible.
- No credentials in any case file; the pipeline rejects files containing a `credentials` field.
- A run standing behind a site claim is linked from that page. If you cannot reproduce a result, open an issue.

## Known incidents

- **2026-12-10 — runs #1 and #2 failed before reaching the case.** The pipeline started the n8n server and then ran `import:workflow` via `docker exec` while the server was still running database migrations. Both processes touched the same SQLite file and one migration ran twice: `SQLITE_ERROR: duplicate column name: createdAt` (run #1) and `storedAt` (run #2). The results from those runs were removed because they documented a flaw in the pipeline, not in the case under test. The pipeline now runs every CLI command in its own one-shot container and never starts the server.

## Licence

MIT for the scripts and case files. Logs and outputs are published as-is.
