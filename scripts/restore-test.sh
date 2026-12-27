#!/usr/bin/env bash
set -euo pipefail
k() { kubectl --context kind-gitops -n dev "$@"; }
id=$(date +%s)
k create job "dump-$id" --from=cronjob/backup
k patch job "dump-$id" --type=merge -p '{"spec":{"ttlSecondsAfterFinished":300}}'
k wait --for=condition=complete "job/dump-$id" --timeout=120s
k create job "restore-$id" --from=cronjob/backup --dry-run=client -o json |
python3 -c '
import json,sys
job=json.load(sys.stdin)
job["spec"]["ttlSecondsAfterFinished"]=300
container=job["spec"]["template"]["spec"]["containers"][0]
del container["envFrom"]
container["volumeMounts"][0]["readOnly"]=True
container["args"]=["""
export PGDATA=/tmp/verify PGHOST=/tmp
initdb -U postgres -A trust >/dev/null
pg_ctl -o "-k /tmp -h localhost" -w start
pg_restore -U postgres --exit-on-error --no-owner -d postgres "$(ls -t /backups/*.dump | head -1)"
psql -U postgres -c "select count(*) as restored_links from links"
pg_ctl -w stop
"""]
json.dump(job,sys.stdout)' | k create -f -
k wait --for=condition=complete "job/restore-$id" --timeout=120s
k logs "job/restore-$id"
