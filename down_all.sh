#!/bin/bash

docker compose down --remove-orphans
# Intentionally avoid global prune commands by default.
# If needed, run cleanup commands manually and consciously.
