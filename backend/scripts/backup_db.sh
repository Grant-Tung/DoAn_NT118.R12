#!/bin/bash
# Wrapper backup DB cho cron: chạy từ thư mục backend.
# Ví dụ cron (backup 2h sáng mỗi ngày):
#   0 2 * * * cd /opt/travelplanner/backend && ./scripts/backup_db.sh >> /var/log/travelplanner-backup.log 2>&1
set -e
cd "$(dirname "$0")/.."
if [ -x "./venv/bin/python" ]; then
  PY="./venv/bin/python"
else
  PY="python3"
fi
exec "$PY" scripts/backup_db.py "$@"
