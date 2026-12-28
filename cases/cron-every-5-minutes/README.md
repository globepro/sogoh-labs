# `cron-every-5-minutes` — `*/5`, `0/5` and `0-59/5` on two cron daemons

Three ways to write "every 5 minutes" in the minute field, run through two
implementations that both call themselves cron:

```
cronie    almalinux:9.5  (cronie 1.5.7, Vixie-lineage parser)   crontab -T / crontab / cronnext / crond
BusyBox   alpine:3.20.3  (BusyBox 1.36.1, miscutils/crond.c)    crond -c /tmp/spool
```

Both daemons get the same four expressions and are observed across one local
hour boundary, so the fires at minute `55` (last slot of the hour) and minute
`00` (first slot of the next hour) can be compared line by line:

| Label | Minute field | What is being tested |
| --- | --- | --- |
| `star-slash-5` | `*/5` | asterisk + step |
| `zero-slash-5` | `0/5` | single number + step |
| `zero-59-slash-5` | `0-59/5` | explicit range + step |
| `five-slash-5` | `5/5` | control: single number ≠ 0 + step |

`five-slash-5` is a control, not a candidate answer: if a daemon accepts `0/5`
because it treats `N/step` as `N-59/step`, it should fire at minute `55`; if it
treats `N/step` as the single minute `N`, it should fire only at minute `5`.

## Arms

1. **Parse arm (cronie)** — for each expression, `crontab -T file` and a real
   `crontab file` install; exit code and stderr are kept verbatim.
2. **Enumeration arm (cronie)** — `cronnext` over a fixed interval that crosses
   `23:45Z → 00:10Z`, per expression file; raw output kept.
3. **Live arm (both daemons)** — the daemon runs with a POSIX `TZ` offset of
   `0..55` minutes chosen so the next local hour boundary is 315–660 s away.
   That keeps the job under ~12 minutes and still catches minute `55` and
   minute `00`. The offset in force is written to `live/timing.txt` and every
   fire line records both UTC and local time with its offset.

The crontab used for the live cronie arm only contains expressions whose
`crontab` install exited 0 (a rejected line would otherwise poison the file).
The BusyBox arm writes all four lines, because BusyBox `crond` parses at load
time and logs/skips per line instead of refusing the file.

## Files

| File | Role |
| --- | --- |
| `expressions.txt` | the four `label|minute field` rows, single source for both arms |
| `sogoh-fire.sh` | run by each cron line: appends `label utc=… local=…` to `/var/log/sogoh-fires.log` |

## What one run captures

- `cronie-image-digest.txt`, `busybox-image-digest.txt` — full digests of both images
- `cronie-os-release.txt`, `cronie-version.txt`, `busybox-version.txt` — OS / package / daemon versions
- `parse/<label>.cron`, `<label>-T.out`, `<label>-install.out`, `<label>-installed.txt`
- `cronnext/help.txt`, `cronnext-version.txt`, `<label>.out`
- `live/timing.txt`, `cronie-crontab.txt`, `cronie-crontab-installed.txt`, `busybox-spool/root`
- `live/cronie-fires.log`, `busybox-fires.log`, daemon logs
- `commands/01..03.txt` — the three copyable `docker run` commands, executed verbatim

## Re-run

Push a change under `cases/cron-every-5-minutes/` (the push trigger), or
dispatch **Evidence — cron every 5 minutes (cronie vs BusyBox, hour boundary)**
manually. `latest` is refused for both tags; the pulled digests are recorded
and used for the container runs. Output is committed to
`results/cron-every-5-minutes/cronie-<version>/`.
