#!/bin/bash

# ==============================
# DATABASE
# ==============================

echo "Starting foundry01db script"

# Read variables from the environment

POSTGRES_REST_API_RELAY_NAME="${POSTGRES_REST_API_RELAY_DB_NAME}"
POSTGRES_REST_API_RELAY_USER="${POSTGRES_REST_API_RELAY_DB_USER}"
POSTGRES_REST_API_RELAY_PASS="${POSTGRES_REST_API_RELAY_DB_PASS}"

POSTGRES_SPIRIT_DB_NAME="${POSTGRES_SPIRIT_DB_NAME}"
POSTGRES_SPIRIT_DB_USER="${POSTGRES_SPIRIT_DB_USER}"
POSTGRES_SPIRIT_DB_PASS="${POSTGRES_SPIRIT_DB_PASS}"

POSTGRES_USER="${POSTGRES_USER:-postgres}"
POSTGRES_HOST="${POSTGRES_HOST:-localhost}"
POSTGRES_PORT="${POSTGRES_PORT:-5432}"

set -e

echo "Starting PostgreSQL in the background..."
docker-entrypoint.sh postgres -c max_connections=200 -c logging_collector=on -c log_min_messages=LOG -c log_directory=/var/log/postgresql &

echo "Waiting for Postgres to be ready..."

until pg_isready -h "$POSTGRES_HOST" -p "$POSTGRES_PORT" -U "$POSTGRES_USER"; do
  echo "Waiting for PostgreSQL..."
  sleep 5
done

echo "Postgres is ready, continuing..."

if [ -n "$POSTGRES_REST_API_RELAY_PASS" ]; then

    echo "Starting REST_API_RELAY setup"

    # 1. Check if the user exists (global)
    USER_EXISTS=$(psql -U "$POSTGRES_USER" -tAc "SELECT 1 FROM pg_roles WHERE rolname='${POSTGRES_REST_API_RELAY_USER}'")

    if [ "$USER_EXISTS" != "1" ]; then
	echo "Creating user '${POSTGRES_REST_API_RELAY_USER}'..."
	psql -U "$POSTGRES_USER" -c "CREATE USER ${POSTGRES_REST_API_RELAY_USER} WITH PASSWORD '${POSTGRES_REST_API_RELAY_PASS}';"
    else
	echo "User '${POSTGRES_REST_API_RELAY_USER}' already exists."
    fi

    # 2. Check if the database exists
    POSTGRES_REST_API_RELAY_EXISTS=$(psql -U "$POSTGRES_USER" -tAc "SELECT 1 FROM pg_database WHERE datname='${POSTGRES_REST_API_RELAY_NAME}'")

    if [ "$POSTGRES_REST_API_RELAY_EXISTS" != "1" ]; then
	echo "Creating database '${POSTGRES_REST_API_RELAY_NAME}' owned by '${POSTGRES_REST_API_RELAY_USER}'..."
	psql -U "$POSTGRES_USER" -c "CREATE DATABASE ${POSTGRES_REST_API_RELAY_NAME} OWNER ${POSTGRES_REST_API_RELAY_USER};"
    else
	echo "Database '${POSTGRES_REST_API_RELAY_NAME}' already exists."
    fi

    # 3. Check if the user has privileges on the database
    REST_API_RELAY_HAS_PRIVILEGES=$(psql -U "$POSTGRES_USER" -d "$POSTGRES_REST_API_RELAY_NAME" -tAc "SELECT has_database_privilege('${POSTGRES_REST_API_RELAY_USER}', '${POSTGRES_REST_API_RELAY_NAME}', 'CONNECT');")

    if [ "$POSTGRES_REST_API_RELAY_HAS_PRIVILEGES" != "t" ]; then
	echo "Granting privileges on '${POSTGRES_REST_API_RELAY_NAME}' to '${POSTGRES_REST_API_RELAY_USER}'..."
	echo "psql -U \"$POSTGRES_USER\" -c \"GRANT ALL PRIVILEGES ON DATABASE ${POSTGRES_REST_API_RELAY_NAME} TO ${POSTGRES_REST_API_RELAY_USER};\""
	psql -U "$POSTGRES_USER" -c "GRANT ALL PRIVILEGES ON DATABASE ${POSTGRES_REST_API_RELAY_NAME} TO ${POSTGRES_REST_API_RELAY_USER};"
    else
	echo "User '${POSTGRES_REST_API_RELAY_USER}' already has access to '${POSTGRES_REST_API_RELAY_NAME}'."
    fi

    echo "REST_API_RELAY setup complete"
fi

if [ -n "$POSTGRES_SPIRIT_DB_PASS" ]; then

    echo "Starting SPIRIT setup"

    # 1. Check if the user exists (global)
    USER_EXISTS=$(psql -U "$POSTGRES_USER" -tAc "SELECT 1 FROM pg_roles WHERE rolname='${POSTGRES_SPIRIT_DB_USER}'")

    if [ "$USER_EXISTS" != "1" ]; then
        echo "Creating user '${POSTGRES_SPIRIT_DB_USER}'..."
        psql -U "$POSTGRES_USER" -c "CREATE USER ${POSTGRES_SPIRIT_DB_USER} WITH PASSWORD '${POSTGRES_SPIRIT_DB_PASS}';"
    else
        echo "User '${POSTGRES_SPIRIT_DB_USER}' already exists."
    fi

    # 2. Check if the database exists
    POSTGRES_SPIRIT_DB_EXISTS=$(psql -U "$POSTGRES_USER" -tAc "SELECT 1 FROM pg_database WHERE datname='${POSTGRES_SPIRIT_DB_NAME}'")

    if [ "$POSTGRES_SPIRIT_DB_EXISTS" != "1" ]; then
        echo "Creating database '${POSTGRES_SPIRIT_DB_NAME}' owned by '${POSTGRES_SPIRIT_DB_USER}'..."
        psql -U "$POSTGRES_USER" -c "CREATE DATABASE ${POSTGRES_SPIRIT_DB_NAME} OWNER ${POSTGRES_SPIRIT_DB_USER};"
    else
        echo "Database '${POSTGRES_SPIRIT_DB_NAME}' already exists."
    fi

    # 3. Check if the user has privileges on the database
    POSTGRES_SPIRIT_HAS_PRIVILEGES=$(psql -U "$POSTGRES_USER" -d "$POSTGRES_SPIRIT_DB_NAME" -tAc "SELECT has_database_privilege('${POSTGRES_SPIRIT_DB_USER}', '${POSTGRES_SPIRIT_DB_NAME}', 'CONNECT');")

    if [ "$POSTGRES_SPIRIT_HAS_PRIVILEGES" != "t" ]; then
        echo "Granting privileges on '${POSTGRES_SPIRIT_DB_NAME}' to '${POSTGRES_SPIRIT_DB_USER}'..."
        echo "psql -U \"$POSTGRES_USER\" -c \"GRANT ALL PRIVILEGES ON DATABASE ${POSTGRES_SPIRIT_DB_NAME} TO ${POSTGRES_SPIRIT_DB_USER};\""
        psql -U "$POSTGRES_USER" -c "GRANT ALL PRIVILEGES ON DATABASE ${POSTGRES_SPIRIT_DB_NAME} TO ${POSTGRES_SPIRIT_DB_USER};"
    else
        echo "User '${POSTGRES_SPIRIT_DB_USER}' already has access to '${POSTGRES_SPIRIT_DB_NAME}'."
    fi

    echo "SPIRIT setup complete"
fi

echo "foundry01db script completed"

# 4. Keep the container running while postgres is active
wait -n
