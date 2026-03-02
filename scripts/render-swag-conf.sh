#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
ENV_FILE="${ROOT_DIR}/.env"
TEMPLATE_FILE="${ROOT_DIR}/etc/swag/config/nginx/site-confs/foundryapp.conf.template"
OUTPUT_FILE="${ROOT_DIR}/etc/swag/config/nginx/site-confs/foundryapp.conf"

if [[ ! -f "${ENV_FILE}" ]]; then
  echo "ERROR: .env file not found at ${ENV_FILE}"
  echo "Create it from .env.sample first."
  exit 1
fi

if [[ ! -f "${TEMPLATE_FILE}" ]]; then
  echo "ERROR: template file not found at ${TEMPLATE_FILE}"
  exit 1
fi

set -a
# shellcheck disable=SC1090
source "${ENV_FILE}"
set +a

if [[ -z "${SERVER_HOSTNAME_ENV:-}" ]]; then
  echo "ERROR: SERVER_HOSTNAME_ENV is empty in .env"
  exit 1
fi

# Escape '&' for safe sed replacement.
safe_hostname="${SERVER_HOSTNAME_ENV//&/\\&}"

sed "s|__SERVER_HOSTNAME__|${safe_hostname}|g" "${TEMPLATE_FILE}" > "${OUTPUT_FILE}"
echo "Rendered SWAG config with SERVER_HOSTNAME_ENV=${SERVER_HOSTNAME_ENV}"
