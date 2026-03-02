#!/bin/bash
set -Eeuo pipefail

DATE="$(date +%Y-%m-%d_%H-%M-%S)"
SOURCE_ROOT="${BACKUP_SOURCE_ROOT:-/opt/foundry}"
BACKUP_ROOT="${BACKUP_TARGET_ROOT:-/opt/backup}"
INSTANCE_REGEX="${BACKUP_INSTANCE_REGEX:-^foundry[0-9]+$}"
MAX_BACKUPS="${MAX_BACKUPS:-84}"
POSTGRES_DUMP_ENABLED="${POSTGRES_DUMP_ENABLED:-true}"
POSTGRES_DUMP_REQUIRED="${POSTGRES_DUMP_REQUIRED:-true}"
POSTGRES_DUMP_USER="${POSTGRES_DUMP_USER:-postgres}"
POSTGRES_DUMP_PASSWORD="${POSTGRES_DUMP_PASSWORD:-}"
POSTGRES_DUMP_PORT="${POSTGRES_DUMP_PORT:-5432}"
POSTGRES_DUMP_HOST_SUFFIX="${POSTGRES_DUMP_HOST_SUFFIX:-db}"
POSTGRES_DUMP_DIR_NAME="postgres"

is_true() {
  case "${1,,}" in
    1|true|yes|on) return 0 ;;
    *) return 1 ;;
  esac
}

dump_postgres_for_instance() {
  local instance="$1"
  local temp_root="$2"

  if ! is_true "${POSTGRES_DUMP_ENABLED}"; then
    return 0
  fi

  local host="${instance}${POSTGRES_DUMP_HOST_SUFFIX}"
  local dump_dir="${temp_root}/${POSTGRES_DUMP_DIR_NAME}"
  local globals_file="${dump_dir}/${host}_globals.sql"

  mkdir -p "${dump_dir}"

  if ! command -v psql >/dev/null 2>&1 || ! command -v pg_dump >/dev/null 2>&1 || ! command -v pg_dumpall >/dev/null 2>&1; then
    echo "Required PostgreSQL client tools are not available in the backup image." >&2
    return 1
  fi

  if [ -z "${POSTGRES_DUMP_USER}" ]; then
    echo "POSTGRES_DUMP_USER is empty." >&2
    return 1
  fi

  if [ -z "${POSTGRES_DUMP_PASSWORD}" ]; then
    echo "POSTGRES_DUMP_PASSWORD is empty; PostgreSQL dump cannot run." >&2
    return 1
  fi

  # Dump roles/global objects (SQL text).
  if ! PGPASSWORD="${POSTGRES_DUMP_PASSWORD}" pg_dumpall \
    --globals-only \
    -h "${host}" \
    -p "${POSTGRES_DUMP_PORT}" \
    -U "${POSTGRES_DUMP_USER}" \
    > "${globals_file}"; then
    rm -f "${globals_file}"
    echo "PostgreSQL globals dump failed for host ${host}." >&2
    return 1
  fi

  mapfile -t DATABASES < <(
    PGPASSWORD="${POSTGRES_DUMP_PASSWORD}" psql \
      -h "${host}" \
      -p "${POSTGRES_DUMP_PORT}" \
      -U "${POSTGRES_DUMP_USER}" \
      -d postgres \
      -At -c "SELECT datname FROM pg_database WHERE datistemplate = false ORDER BY datname;"
  )

  if [ "${#DATABASES[@]}" -eq 0 ]; then
    echo "No databases found for host ${host}." >&2
    rm -f "${globals_file}"
    return 1
  fi

  for DB_NAME in "${DATABASES[@]}"; do
    DUMP_FILE="${dump_dir}/${host}_${DB_NAME}.dump"
    if ! PGPASSWORD="${POSTGRES_DUMP_PASSWORD}" pg_dump \
      -h "${host}" \
      -p "${POSTGRES_DUMP_PORT}" \
      -U "${POSTGRES_DUMP_USER}" \
      -d "${DB_NAME}" \
      -Fc \
      -f "${DUMP_FILE}"; then
      rm -f "${DUMP_FILE}"
      echo "PostgreSQL dump failed for ${host}/${DB_NAME}." >&2
      return 1
    fi
  done

  echo "PostgreSQL dumps completed for ${instance} in ${dump_dir}"
  return 0
}

if ! [[ "${MAX_BACKUPS}" =~ ^[0-9]+$ ]] || [ "${MAX_BACKUPS}" -lt 1 ]; then
  echo "Invalid MAX_BACKUPS value: ${MAX_BACKUPS}" >&2
  exit 1
fi

mapfile -t INSTANCES < <(
  find "${SOURCE_ROOT}" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | sort -u
)

if [ "${#INSTANCES[@]}" -eq 0 ]; then
  echo "No instance directories found under ${SOURCE_ROOT}."
  exit 0
fi

FOUND_ANY=0
for INSTANCE in "${INSTANCES[@]}"; do
  if [[ ! "${INSTANCE}" =~ ${INSTANCE_REGEX} ]]; then
    continue
  fi

  SOURCE_DIR=""
  for CANDIDATE in \
    "${SOURCE_ROOT}/${INSTANCE}/data/Data/worlds" \
    "${SOURCE_ROOT}/${INSTANCE}/data/worlds"; do
    if [ -d "${CANDIDATE}" ]; then
      SOURCE_DIR="${CANDIDATE}"
      break
    fi
  done

  if [ -z "${SOURCE_DIR}" ]; then
    echo "Skipping ${INSTANCE}: no worlds directory found."
    continue
  fi

  FOUND_ANY=1
  INSTANCE_BACKUP_DIR="${BACKUP_ROOT}/${INSTANCE}"
  mkdir -p "${INSTANCE_BACKUP_DIR}"

  TMP_DIR="$(mktemp -d "/tmp/${INSTANCE}_backup_XXXXXX")"
  if ! dump_postgres_for_instance "${INSTANCE}" "${TMP_DIR}"; then
    rm -rf "${TMP_DIR}"
    if is_true "${POSTGRES_DUMP_REQUIRED}"; then
      echo "Backup aborted for ${INSTANCE} because PostgreSQL dump is required." >&2
      exit 1
    fi
    echo "Continuing without PostgreSQL dump for ${INSTANCE}."
  fi

  BACKUP_FILE="${INSTANCE_BACKUP_DIR}/backup_${INSTANCE}_${DATE}.tar.gz"
  WORLDS_PARENT_DIR="$(dirname "${SOURCE_DIR}")"
  WORLDS_DIR_NAME="$(basename "${SOURCE_DIR}")"
  if find "${TMP_DIR}/${POSTGRES_DUMP_DIR_NAME}" -maxdepth 1 -type f -name "*.dump" | grep -q .; then
    tar -czf "${BACKUP_FILE}" \
      -C "${WORLDS_PARENT_DIR}" "${WORLDS_DIR_NAME}" \
      -C "${TMP_DIR}" "${POSTGRES_DUMP_DIR_NAME}"
  else
    tar -czf "${BACKUP_FILE}" -C "${WORLDS_PARENT_DIR}" "${WORLDS_DIR_NAME}"
  fi
  rm -rf "${TMP_DIR}"

  ls -1t "${INSTANCE_BACKUP_DIR}/backup_${INSTANCE}_"*.tar.gz 2>/dev/null \
    | tail -n +"$((MAX_BACKUPS + 1))" \
    | xargs -r rm --

  echo "Backup completed for ${INSTANCE}: ${BACKUP_FILE}"
done

if [ "${FOUND_ANY}" -eq 0 ]; then
  echo "No matching Foundry worlds directories found under ${SOURCE_ROOT}."
fi
