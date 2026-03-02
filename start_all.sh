#!/bin/bash

set -euo pipefail

bash ./scripts/render-swag-conf.sh

echo "Start docker compose"
docker compose up -d --force-recreate --build
