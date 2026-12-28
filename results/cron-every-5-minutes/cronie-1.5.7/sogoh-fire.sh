#!/bin/sh
# Sogoh cron lab: append one timestamped line per firing.
# $1 = expression label supplied by the crontab line.
printf '%s utc=%s local=%s\n' "$1" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(date +%Y-%m-%dT%H:%M:%S%z)" >> /var/log/sogoh-fires.log
