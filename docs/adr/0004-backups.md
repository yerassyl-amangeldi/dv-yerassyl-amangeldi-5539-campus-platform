# 0004. Backups with mysqldump and a systemd timer

**Decision:** a timer on the database VM runs `mysqldump`, uploads to Blob Storage; a lifecycle rule deletes files after 7 days.

**Alternatives:** Kubernetes CronJob (needs an extra image with both mysqldump and az); disk snapshots (cannot restore single data).

**Why:** simple to explain and the restore is tested.
