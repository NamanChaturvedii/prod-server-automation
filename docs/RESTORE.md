# MongoDB Restore Runbook (KundaliGyan)

## Backups
- CronJob `mongo-backup` (ns kundaligyan), every 6h (Asia/Kolkata): mongodump --gzip -> S3
- s3://naman-prod-backups-287629436195/backups/kundaligyan/<YYYY-MM-DD_HHMM>.archive.gz + latest.archive.gz
- Bucket: versioned, encrypted (SSE-S3), public access blocked, 30-day expiry; server role has no s3:DeleteObject

## Restore
    cd ansible
    ansible-playbook restore.yml                       # latest
    ansible-playbook restore.yml -e restore_key=backups/kundaligyan/<file>.archive.gz
Steps: scale kg-server to 0 -> Job downloads from S3 -> mongorestore --drop -> scale kg-server to 1 (always)

## Restore test log
| Date | Scenario | Backup used | Result | Restore time |
|---|---|---|---|---|
| 2026-11-28 | dropDatabase on prod | latest.archive.gz | users 1 + indexes restored, login OK | 24.4 s |
