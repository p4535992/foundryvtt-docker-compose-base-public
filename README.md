# Foundry VTT Docker Compose Base

## Overview
This repository provides a root `docker-compose.yml` for:
- DuckDNS
- SWAG (reverse proxy + TLS)
- Foundry VTT (`foundry01`)
- PostgreSQL for relay/spirit data (`foundry01db`)
- Foundry REST API Relay (`foundry01restapirelay`)
- A generic cron-based backup service (`foundrybackup`)

The backup service is now multi-instance aware: it can back up `foundry01`, `foundry02`, `foundry03`, and any other instance that follows the same folder naming pattern.

## Step-by-Step Guide
For a full setup flow starting from the latest GitHub release, see:
- `docs/GUIDE_STEP_BY_STEP.md`
This guide includes Docker Engine + Docker Compose installation commands and a suggested Linux deployment path under `/opt/FOLDER_WHERE_IS_THE_DOCKER_COMPOSE` (reference only, not mandatory).

## Root Compose Structure (`docker-compose.yml`)
The root compose file defines one bridge network (`foundryvtt-net`) and these services:

1. `duckdns`
- Keeps the DuckDNS record updated.
- Uses only environment variables and the shared Docker network.

2. `swag`
- Terminates TLS and exposes ports 80/443.
- Reads nginx config from `./etc/swag/config:/config`.

3. `foundry01`
- Main Foundry VTT container (`felddy/foundryvtt`).
- Stores persistent Foundry data in `./etc/foundry01/data:/data`.
- Stores container cache in `./etc/foundry01/container_cache:/container_cache`.

4. `foundry01db`
- PostgreSQL container built from `./foundry01db`.
- Persists DB files in `./etc/foundry01db/data`.
- Persists DB logs in `./etc/foundry01db/log`.

5. `foundry01restapirelay`
- REST API relay container.
- Depends on `foundry01db` healthcheck.
- Built from `./foundry01restapirelay`.
- Stores relay data in `./etc/foundry01restapirelay/data:/app/data`.

6. `foundrybackup`
- Backup container built from `./foundrybackup`.
- Scans all Foundry instance folders from `./etc` mounted read-only.
- Writes `.tar.gz` archives to `./backups/foundrybackup`.
- Includes a PostgreSQL dump in each archive (per instance host).
- Runs on cron schedule from `.env` (fallback template: `foundrybackup/crontab.txt`).

## Volume/Path Mapping Reference
Use this as the authoritative path map for the root stack:

- `swag`: host `./etc/swag/config` -> container `/config`
- `foundry01`: host `./etc/foundry01/data` -> container `/data`
- `foundry01`: host `./etc/foundry01/container_cache` -> container `/container_cache`
- `foundry01db`: host `./etc/foundry01db/data` -> container `/var/lib/postgresql/data`
- `foundry01db`: host `./etc/foundry01db/log` -> container `/var/log/postgresql`
- `foundry01restapirelay`: host `./etc/foundry01restapirelay/data` -> container `/app/data`
- `foundrybackup`: host `./etc` -> container `/opt/foundry` (read-only)
- `foundrybackup`: host `./backups/foundrybackup` -> container `/opt/backup`

## Generic Backup Behavior
The backup script (`foundrybackup/backup.sh`) now:
- discovers world folders automatically under:
  - `/opt/foundry/foundry*/data/Data/worlds`
  - `/opt/foundry/foundry*/data/worlds`
- accepts instances matching `BACKUP_INSTANCE_REGEX` (default `^foundry[0-9]+$`)
- writes each instance backup into its own folder:
  - `/opt/backup/foundry01/...`
  - `/opt/backup/foundry02/...`
  - `/opt/backup/foundry03/...`
- runs PostgreSQL dumps against `foundryNNdb` and includes:
  - one `.dump` (custom format) per database in `postgres/`
  - one `*_globals.sql` file for roles/global objects
- applies retention per instance with `MAX_BACKUPS` (mapped from `.env`, default `84`)

### Is `/opt/backup` still valid?
Yes. `/opt/backup` is an internal container path. It is valid as long as it is mapped to a host directory (`./backups/foundrybackup:/opt/backup` in `docker-compose.yml`).

## Adding `foundry02`, `foundry03`, etc.
To add a new Foundry instance:

1. Copy the `foundry01` service block in `docker-compose.yml`.
2. Rename service/container and env keys (for example `foundry02`, `FOUNDRY02_*`).
3. Change ports to unique values.
4. Set volume to:
- `./etc/foundry02/data:/data`

After that, backups are automatic if the instance folder follows `foundryNN` naming.

## Configuration
1. Copy `.env.sample` to `.env` and fill values.
2. Prepare host folders and Linux permissions:

```sh
sudo ./foundryspiritchangepermission.sh
```

3. Validate compose:

```sh
docker compose config
```

4. Start stack:

```sh
docker compose up -d
```

## Environment Variables (`.env`)
The `.env` file controls container configuration. Use `.env.sample` as template.

| Name | Purpose | Default |
| --- | --- | --- |
| `SERVER_HOSTNAME_ENV` | Public hostname used by SWAG and Foundry proxy settings | Required (no default) |
| `TZ_ENV` | Global timezone for all containers | Required (no default) |
| `DUCKDNS_PUID_ENV` | DuckDNS container user ID (PUID) | Required (no default) |
| `DUCKDNS_PGID_ENV` | DuckDNS container group ID (PGID) | Required (no default) |
| `DUCKDNS_SUBDOMAINS_ENV` | DuckDNS subdomain (without `.duckdns.org`) | Required (no default) |
| `DUCKDNS_TOKEN_ENV` | DuckDNS account token | Required (no default) |
| `SWAG_PUID_ENV` | SWAG container user ID (PUID) | Required (no default) |
| `SWAG_PGID_ENV` | SWAG container group ID (PGID) | Required (no default) |
| `SWAG_VALIDATION_ENV` | SWAG certificate validation method (for example `http`) | Required (no default) |
| `SWAG_DUCKDNS_TOKEN_ENV` | DuckDNS token used by SWAG for validation | Required (no default) |
| `SWAG_EMAIL_ENV` | Email used for certificate notifications | Required (no default) |
| `SWAG_HTTP_PORT_ENV` | Host port mapped to container port `80` | Required (no default) |
| `SWAG_HTTPS_PORT_ENV` | Host port mapped to container port `443` | Required (no default) |
| `FOUNDRY01_IMAGE_TAG_ENV` | Foundry Docker image tag | Required (no default) |
| `FOUNDRY01_ADMIN_KEY_ENV` | Foundry admin key | Required (no default) |
| `FOUNDRY01_LICENSE_KEY_ENV` | Foundry license key | Required (no default) |
| `FOUNDRY01_TARGET_PORT_ENV` | Foundry internal target port | Required (no default) |
| `FOUNDRY01_PUBLISHED_PORT_ENV` | Host published port for Foundry | Required (no default) |
| `FOUNDRY01DB_POSTGRES_TAG_ENV` | PostgreSQL image tag for `foundry01db` | Required (no default) |
| `FOUNDRY01DB_ROOT_USERNAME_ENV` | PostgreSQL superuser username | Required (no default) |
| `FOUNDRY01DB_ROOT_PASSWORD_ENV` | PostgreSQL superuser password | Required (no default) |
| `FOUNDRY01DB_POSTGRES_REST_API_RELAY_DB_NAME_ENV` | Database name for REST API Relay | Required (no default) |
| `FOUNDRY01DB_POSTGRES_REST_API_RELAY_DB_USER_ENV` | Database user for REST API Relay | Required (no default) |
| `FOUNDRY01DB_POSTGRES_REST_API_RELAY_DB_PASS_ENV` | Database password for REST API Relay user | Required (no default) |
| `FOUNDRY01DB_POSTGRES_SPIRIT_DB_NAME_ENV` | Spirit database name | Required (no default) |
| `FOUNDRY01DB_POSTGRES_SPIRIT_DB_USER_ENV` | Spirit database user | Required (no default) |
| `FOUNDRY01DB_POSTGRES_SPIRIT_DB_PASS_ENV` | Spirit database password | Required (no default) |
| `FOUNDRY01RESTAPIRELAY_UID_ENV` | Linux UID used to own relay data on host | Empty string (script fallback to current user) |
| `FOUNDRY01RESTAPIRELAY_GID_ENV` | Linux GID used to own relay data on host | Empty string (script fallback to current group) |
| `FOUNDRY01RESTAPIRELAY_TAG_ENV` | Base PostgreSQL tag passed to relay Docker build | `latest` |
| `FOUNDRYBACKUP_MAX_BACKUPS_ENV` | Max backup archives kept per instance | `84` |
| `FOUNDRYBACKUP_CRON_SCHEDULE_ENV` | Backup cron schedule (5-field cron) | `"0 */12 * * *"` |
| `FOUNDRYBACKUP_POSTGRES_DUMP_ENABLED_ENV` | Enable PostgreSQL dump during backup | `true` |
| `FOUNDRYBACKUP_POSTGRES_DUMP_REQUIRED_ENV` | Fail backup if PostgreSQL dump fails | `true` |
| `FOUNDRYBACKUP_POSTGRES_DUMP_USER_ENV` | PostgreSQL user for dumps | `postgres` (compose fallback) |
| `FOUNDRYBACKUP_POSTGRES_DUMP_PASSWORD_ENV` | PostgreSQL password for dumps | Empty string (compose fallback) |
| `FOUNDRYBACKUP_POSTGRES_DUMP_PORT_ENV` | PostgreSQL port for dumps | `5432` |
| `FOUNDRYBACKUP_POSTGRES_DUMP_HOST_SUFFIX_ENV` | Host suffix used for DB host resolution (`foundryNN` + suffix) | `db` |

## Data Safety (First Run)
To avoid accidental startup with empty host folders, the root compose file uses bind mounts with `create_host_path: false`.
If a required host path is missing, `docker compose up` fails instead of creating an empty directory silently.

Before first startup (or after path changes), verify required folders:

```sh
ls -la ./etc/foundry01/data
ls -la ./etc/foundry01/container_cache
ls -la ./etc/foundry01db/data
ls -la ./etc/foundry01db/log
ls -la ./etc/swag/config
ls -la ./backups/foundrybackup
```

Important:
- Do not use aggressive global prune commands unless you explicitly want global Docker cleanup.
- Keep secrets only in `.env` (and never commit `.env`).

## Operations
Common commands:

```sh
docker compose ps
docker compose logs -f
docker compose restart foundrybackup
docker compose down
```

Optional helper scripts:

```sh
./foundryspiritchangepermission.sh
./start_all.sh
./start_all_no_proxy.sh
./down_all.sh
```

## Backup Tuning
Backup settings are controlled by `.env` and mapped into `foundrybackup`:
- `FOUNDRYBACKUP_MAX_BACKUPS_ENV` -> `MAX_BACKUPS` (default `84`)
- `FOUNDRYBACKUP_CRON_SCHEDULE_ENV` -> `BACKUP_CRON_SCHEDULE` (default `0 */12 * * *`)
- `FOUNDRYBACKUP_POSTGRES_DUMP_ENABLED_ENV` -> `POSTGRES_DUMP_ENABLED` (default `true`)
- `FOUNDRYBACKUP_POSTGRES_DUMP_REQUIRED_ENV` -> `POSTGRES_DUMP_REQUIRED` (default `true`)
- `FOUNDRYBACKUP_POSTGRES_DUMP_USER_ENV` -> `POSTGRES_DUMP_USER`
- `FOUNDRYBACKUP_POSTGRES_DUMP_PASSWORD_ENV` -> `POSTGRES_DUMP_PASSWORD`
- `FOUNDRYBACKUP_POSTGRES_DUMP_PORT_ENV` -> `POSTGRES_DUMP_PORT` (default `5432`)
- `FOUNDRYBACKUP_POSTGRES_DUMP_HOST_SUFFIX_ENV` -> `POSTGRES_DUMP_HOST_SUFFIX` (default `db`)

Static container path settings in `docker-compose.yml`:
- `BACKUP_SOURCE_ROOT=/opt/foundry`
- `BACKUP_TARGET_ROOT=/opt/backup`

Optional advanced filter (not set by default in compose):
- `BACKUP_INSTANCE_REGEX` (default `^foundry[0-9]+$`)

Cron template fallback is in:
- `foundrybackup/crontab.txt`

## Foundry REST API Relay (PostgreSQL)
Quick start:

```sh
docker-compose -f foundry01restapirelay/docker-compose.postgres.yml up -d
docker-compose -f foundry01restapirelay/docker-compose.postgres.yml exec relay pnpm run db:reset
docker-compose -f foundry01restapirelay/docker-compose.postgres.yml logs relay
```

Full step-by-step:

```sh
docker-compose -f foundry01restapirelay/docker-compose.postgres.yml up -d db
docker-compose -f foundry01restapirelay/docker-compose.postgres.yml ps
docker-compose -f foundry01restapirelay/docker-compose.postgres.yml exec relay pnpm run db:reset
docker-compose -f foundry01restapirelay/docker-compose.postgres.yml up -d relay
docker-compose -f foundry01restapirelay/docker-compose.postgres.yml logs -f relay
```

Admin user during reset:

```sh
ADMIN_EMAIL=your@email.com ADMIN_PASSWORD=your-secure-password docker-compose -f foundry01restapirelay/docker-compose.postgres.yml exec relay pnpm run db:reset
```

# LICENSES DETAILS

## Documentation Policy
- Keep this README and top-level documentation in English.
- Update this section when services/images/build contexts in `docker-compose.yml` change.
- Keep links to upstream license files current when updating embedded third-party folders.

## Project License Files
This section tracks licenses for:
- this repository,
- bundled third-party source folders included in this repo,
- runtime services referenced by the root `docker-compose.yml`,
- base images used by local Docker build contexts.

Baseline last reviewed: **March 6, 2026**.

### Local Repository and Bundled Source Folders

| Component | Path | Project URL | License (full name) | License URL / Evidence |
|---|---|---|---|---|
| Foundry VTT Docker Compose Base (this repository) | `.` | https://github.com/p4535992/foundryvtt-docker-compose-base-public | MIT License | [LICENSE](LICENSE) |
| Embedded `felddy/foundryvtt-docker` source snapshot | `foundry01/` | https://github.com/felddy/foundryvtt-docker | MIT License | [foundry01/LICENSE](foundry01/LICENSE) |
| Embedded `ThreeHats/foundryvtt-rest-api-relay` source snapshot | `foundry01restapirelay/` | https://github.com/ThreeHats/foundryvtt-rest-api-relay | MIT License | [foundry01restapirelay/LICENSE](foundry01restapirelay/LICENSE) |

### Runtime Services in Root `docker-compose.yml`

| Service | Image / Build Reference | Project URL | License (full name) | License URL |
|---|---|---|---|---|
| `duckdns` | `ghcr.io/linuxserver/duckdns` | https://github.com/linuxserver/docker-duckdns | GNU General Public License v3.0 | https://github.com/linuxserver/docker-duckdns/blob/master/LICENSE |
| `swag` | `ghcr.io/linuxserver/swag` | https://github.com/linuxserver/docker-swag | GNU General Public License v3.0 | https://github.com/linuxserver/docker-swag/blob/master/LICENSE |
| `foundry01` | `felddy/foundryvtt` | https://github.com/felddy/foundryvtt-docker | MIT License | https://github.com/felddy/foundryvtt-docker/blob/main/LICENSE |
| `foundry01db` | local build (`foundry01db/Dockerfile`) from `postgres:${FOUNDRY01DB_POSTGRES_TAG_ENV}` | https://www.postgresql.org/ | PostgreSQL License | https://www.postgresql.org/about/licence/ |
| `foundry01spirit` | local build (`foundry01spirit/Dockerfile`) from `${FOUNDRY01SPIRIT_BASE_IMAGE_ENV}` (default `eclipse-temurin:21-jre`) | https://github.com/adoptium/containers | GNU General Public License v2 with Classpath Exception (OpenJDK binaries) | https://openjdk.org/legal/gplv2+ce.html |
| `foundry01restapirelay` | local build (`foundry01restapirelay/Dockerfile`) | https://github.com/ThreeHats/foundryvtt-rest-api-relay | MIT License | [foundry01restapirelay/LICENSE](foundry01restapirelay/LICENSE) |
| `foundrybackup` | local build (`foundrybackup/Dockerfile`) from `alpine:latest` | https://www.alpinelinux.org/ | Multiple open-source licenses (distribution-level) | https://www.alpinelinux.org/licenses/ |

### External Proprietary Platform Notice

| Component | Project URL | License (full name) | License URL |
|---|---|---|---|
| Foundry Virtual Tabletop software (used by `foundry01`) | https://foundryvtt.com/ | Foundry Virtual Tabletop End User License Agreement | https://foundryvtt.com/article/license |

### Notes
- Local scripts and configuration files in this repository are covered by the root MIT license unless a file states otherwise.
- Docker images include many OS/application packages; those transitive package licenses are not fully enumerated here and may be mixed.
- `foundry01spirit` is a Docker build context for a Quarkus artifact; the application artifact itself may have additional dependency licenses that should be tracked in its source repository.

