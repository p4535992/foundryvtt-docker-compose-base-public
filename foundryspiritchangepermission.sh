#!/usr/bin/env bash

###############################################################################
# FOUNDRYVTT DOCKER COMPOSE BASE - DIRECTORY & PERMISSION SETUP
#
# Prepare host folders used by Docker bind mounts and apply Linux ownership.
# It supports multi-instance layouts like foundry01, foundry02, ... automatically.
###############################################################################

set -u

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
cd "$ROOT_DIR"

if [[ -f ".env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source ".env"
  set +a
fi

CURRENT_UID="$(id -u)"
CURRENT_GID="$(id -g)"

resolve_numeric_id() {
  local value="$1"
  local fallback="$2"
  if [[ "$value" =~ ^[0-9]+$ ]]; then
    printf '%s' "$value"
  else
    printf '%s' "$fallback"
  fi
}

safe_chown_recursive() {
  local owner="$1"
  local path="$2"
  if chown -R "$owner" "$path" 2>/dev/null; then
    echo "  chown $owner -> $path"
  else
    echo "  WARN: unable to run chown $owner on $path (insufficient permissions?)"
  fi
}

create_and_secure_dir() {
  local path="$1"
  local owner="$2"
  local mode="$3"
  mkdir -p "$path"
  chmod "$mode" "$path"
  safe_chown_recursive "$owner" "$path"
}

DUCKDNS_UID="$(resolve_numeric_id "${DUCKDNS_PUID_ENV:-$CURRENT_UID}" "$CURRENT_UID")"
DUCKDNS_GID="$(resolve_numeric_id "${DUCKDNS_PGID_ENV:-$CURRENT_GID}" "$CURRENT_GID")"
SWAG_UID="$(resolve_numeric_id "${SWAG_PUID_ENV:-$CURRENT_UID}" "$CURRENT_UID")"
SWAG_GID="$(resolve_numeric_id "${SWAG_PGID_ENV:-$CURRENT_GID}" "$CURRENT_GID")"
POSTGRES_UID="$(resolve_numeric_id "${POSTGRES_UID_ENV:-999}" "999")"
POSTGRES_GID="$(resolve_numeric_id "${POSTGRES_GID_ENV:-999}" "999")"
FOUNDRY_UID="$(resolve_numeric_id "${FOUNDRY_UID_ENV:-$CURRENT_UID}" "$CURRENT_UID")"
FOUNDRY_GID="$(resolve_numeric_id "${FOUNDRY_GID_ENV:-$CURRENT_GID}" "$CURRENT_GID")"
RELAY_UID="$(resolve_numeric_id "${FOUNDRY01RESTAPIRELAY_UID_ENV:-$CURRENT_UID}" "$CURRENT_UID")"
RELAY_GID="$(resolve_numeric_id "${FOUNDRY01RESTAPIRELAY_GID_ENV:-$CURRENT_GID}" "$CURRENT_GID")"
SPIRIT_UID="$(resolve_numeric_id "${FOUNDRY01SPIRIT_UID_ENV:-$CURRENT_UID}" "$CURRENT_UID")"
SPIRIT_GID="$(resolve_numeric_id "${FOUNDRY01SPIRIT_GID_ENV:-$CURRENT_GID}" "$CURRENT_GID")"
BACKUP_UID="$(resolve_numeric_id "${FOUNDRYBACKUP_UID_ENV:-$CURRENT_UID}" "$CURRENT_UID")"
BACKUP_GID="$(resolve_numeric_id "${FOUNDRYBACKUP_GID_ENV:-$CURRENT_GID}" "$CURRENT_GID")"

###############################################################################
# BASE DIRECTORIES
###############################################################################
echo "==> Directory base"
mkdir -p "./etc" "./backups"

###############################################################################
# DUCKDNS
###############################################################################
echo "==> DuckDNS"
create_and_secure_dir "./etc/duckdns" "${DUCKDNS_UID}:${DUCKDNS_GID}" 775

###############################################################################
# SWAG
###############################################################################
echo "==> SWAG"
create_and_secure_dir "./etc/swag/config" "${SWAG_UID}:${SWAG_GID}" 775
create_and_secure_dir "./etc/swag/config/nginx" "${SWAG_UID}:${SWAG_GID}" 775
create_and_secure_dir "./etc/swag/config/nginx/site-confs" "${SWAG_UID}:${SWAG_GID}" 775

###############################################################################
# FOUNDRY APP INSTANCES
###############################################################################
echo "==> Foundry instances"
foundry_instances=()
if [[ -d "./etc" ]]; then
  for candidate in ./etc/*; do
    [[ -d "$candidate" ]] || continue
    candidate_name="$(basename "$candidate")"
    if [[ "$candidate_name" =~ ^foundry[0-9]+$ ]]; then
      foundry_instances+=("$candidate")
    fi
  done
fi

if [[ ${#foundry_instances[@]} -eq 0 ]]; then
  default_instance="${FOUNDRY_DEFAULT_INSTANCE_ENV:-foundry01}"
  foundry_instances=("./etc/${default_instance}")
fi

for instance_dir in "${foundry_instances[@]}"; do
  instance_name="$(basename "$instance_dir")"
  echo "  - $instance_name"
  create_and_secure_dir "$instance_dir/data" "${FOUNDRY_UID}:${FOUNDRY_GID}" 775
  create_and_secure_dir "$instance_dir/container_cache" "${FOUNDRY_UID}:${FOUNDRY_GID}" 775
done

###############################################################################
# POSTGRESQL INSTANCES
###############################################################################
echo "==> PostgreSQL instances"
postgres_instances=()
if [[ -d "./etc" ]]; then
  for candidate in ./etc/*; do
    [[ -d "$candidate" ]] || continue
    candidate_name="$(basename "$candidate")"
    if [[ "$candidate_name" =~ ^foundry[0-9]+db$ ]]; then
      postgres_instances+=("$candidate")
    fi
  done
fi

if [[ ${#postgres_instances[@]} -eq 0 ]]; then
  default_instance="${FOUNDRY_DEFAULT_INSTANCE_ENV:-foundry01}"
  postgres_instances=("./etc/${default_instance}db")
fi

for db_dir in "${postgres_instances[@]}"; do
  db_name="$(basename "$db_dir")"
  echo "  - $db_name"
  create_and_secure_dir "$db_dir/data" "${POSTGRES_UID}:${POSTGRES_GID}" 700
  create_and_secure_dir "$db_dir/log" "${POSTGRES_UID}:${POSTGRES_GID}" 775
done

###############################################################################
# FOUNDRY REST API RELAY
###############################################################################
echo "==> Foundry REST API Relay"
create_and_secure_dir "./etc/foundry01restapirelay/data" "${RELAY_UID}:${RELAY_GID}" 775

###############################################################################
# FOUNDRY SPIRIT
###############################################################################
echo "==> Foundry Spirit"
create_and_secure_dir "./etc/foundry01spirit/log" "${SPIRIT_UID}:${SPIRIT_GID}" 775

###############################################################################
# BACKUP
###############################################################################
echo "==> Foundry backup"
create_and_secure_dir "./backups/foundrybackup" "${BACKUP_UID}:${BACKUP_GID}" 775

###############################################################################
# ROOT SHELL SCRIPTS
###############################################################################
echo "==> Make root shell scripts executable"
chmod +x ./*.sh 2>/dev/null || true

###############################################################################
# DONE
###############################################################################
echo "==> Setup completed successfully"
echo "Applied UID:GID values:"
echo "  DUCKDNS=${DUCKDNS_UID}:${DUCKDNS_GID}"
echo "  SWAG=${SWAG_UID}:${SWAG_GID}"
echo "  FOUNDRY=${FOUNDRY_UID}:${FOUNDRY_GID}"
echo "  POSTGRES=${POSTGRES_UID}:${POSTGRES_GID}"
echo "  RELAY=${RELAY_UID}:${RELAY_GID}"
echo "  SPIRIT=${SPIRIT_UID}:${SPIRIT_GID}"
echo "  BACKUP=${BACKUP_UID}:${BACKUP_GID}"
