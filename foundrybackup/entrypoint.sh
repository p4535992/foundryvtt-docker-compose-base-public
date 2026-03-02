#!/bin/sh
set -eu

DEFAULT_CRON_FILE="/etc/backup/default-crontab.txt"
DEFAULT_CRON_SCHEDULE="0 */12 * * *"

if [ -f "${DEFAULT_CRON_FILE}" ]; then
  TEMPLATE_LINE="$(awk 'NF >= 6 && $1 !~ /^#/ {print; exit}' "${DEFAULT_CRON_FILE}" || true)"
  if [ -n "${TEMPLATE_LINE}" ]; then
    DEFAULT_CRON_SCHEDULE="$(printf '%s\n' "${TEMPLATE_LINE}" | awk '{print $1" "$2" "$3" "$4" "$5}')"
  fi
fi

BACKUP_CRON_SCHEDULE="${BACKUP_CRON_SCHEDULE:-${DEFAULT_CRON_SCHEDULE}}"

if [ "$(printf '%s\n' "${BACKUP_CRON_SCHEDULE}" | awk '{print NF}')" -ne 5 ]; then
  echo "Invalid BACKUP_CRON_SCHEDULE='${BACKUP_CRON_SCHEDULE}'. Expected 5 cron fields." >&2
  exit 1
fi

printf '%s /usr/local/bin/backup.sh\n' "${BACKUP_CRON_SCHEDULE}" > /etc/crontabs/root
echo "Using BACKUP_CRON_SCHEDULE=${BACKUP_CRON_SCHEDULE}"
echo "Using MAX_BACKUPS=${MAX_BACKUPS:-84}"
echo "Using POSTGRES_DUMP_ENABLED=${POSTGRES_DUMP_ENABLED:-true}"
echo "Using POSTGRES_DUMP_REQUIRED=${POSTGRES_DUMP_REQUIRED:-true}"

exec crond -f -d 8
