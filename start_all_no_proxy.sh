#!/bin/bash

echo "Starting core stack (without swag and duckdns)..."
docker compose up -d --force-recreate --build \
  foundry01 \
  foundry01db \
  foundry01restapirelay \
  foundrybackup
