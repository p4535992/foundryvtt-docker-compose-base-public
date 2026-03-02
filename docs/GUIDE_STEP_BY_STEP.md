# Foundry Spirit Docker Compose - Step-by-Step Guide

This guide explains how to install and run this project starting from the latest GitHub release package.

## 1. Prerequisites
- Linux host (or Linux VM) with shell access.
- `sudo` access for permission setup.
- Internet access to pull images from registries.

### Reference only: buying a VPS on Contabo (minimum 8 GB RAM)
This is only a reference example, not a strict requirement.  
If you choose Contabo, select a Linux VPS plan with at least `8 GB RAM`, then:
1. Create your Contabo account and complete billing/verification.
2. Choose a VPS with `>= 8 GB RAM`, Linux OS, and a data center close to your users.
3. Add SSH key access during provisioning (recommended) and deploy the server.
4. Connect to the machine, update the system, install Docker + Docker Compose, then continue with this guide.

### Reference only: using MobaXterm (beginner-friendly)
If you are on Windows and have limited Linux experience, `MobaXterm` can help with:
- SSH connection to your VPS using password or private key.
- Easy file transfer (SFTP panel) to inspect or move project files.
- Local port forwarding for testing remote services from your PC.

Example local forwarding with MobaXterm:
- Local port `30004` -> Remote `127.0.0.1:30004` (Foundry app port example).
- Then open `http://localhost:30004` in your local browser.

This is a suggestion only; any SSH client that supports tunneling is valid.

Reference image:

![MobaXterm SSH tunnel reference](imgs/mobaxterm-port-forward-reference.svg)

### Reference only: install Midnight Commander (beginner-friendly file navigation)
`Midnight Commander` (`mc`) is a text-based two-panel file manager that can simplify navigation and file operations on Linux servers.

Install command examples:

```sh
# Debian / Ubuntu
sudo apt update && sudo apt install -y mc

# RHEL / Rocky / AlmaLinux / CentOS
sudo dnf install -y mc

# Alpine
sudo apk add mc
```

Start it:

```sh
mc
```

Useful keys:
- `Tab`: switch between left/right panel.
- `F5`: copy selected file/folder.
- `F6`: move/rename selected file/folder.
- `F10`: quit.

Reference image:

![Midnight Commander two-panel reference](imgs/midnight-commander-reference.svg)

## 2. Install Docker Engine and Docker Compose Plugin
If Docker is not installed yet, use one of these examples.

Debian / Ubuntu:

```sh
sudo apt update
sudo apt install -y ca-certificates curl gnupg
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo ${VERSION_CODENAME}) stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

RHEL / Rocky / AlmaLinux / CentOS:

```sh
sudo dnf -y install dnf-plugins-core
sudo dnf config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo
sudo dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

Enable and verify:

```sh
sudo systemctl enable --now docker
docker --version
docker compose version
```

Optional (run Docker without `sudo`):

```sh
sudo groupadd docker 2>/dev/null || true
sudo usermod -aG docker "$USER"
```

Then logout/login (or open a new shell session) before running Docker as non-root.

## 3. Download the Latest Release
1. Open the latest release page:
- `https://github.com/p4535992/foundryvtt-docker-compose-base/releases/latest`
2. Under **Assets**, download:
- `Source code (zip)` or
- `Source code (tar.gz)`

Optional CLI example (`tar.gz`):

```sh
LATEST_TAG="$(curl -fsSL https://api.github.com/repos/p4535992/foundryvtt-docker-compose-base/releases/latest | jq -r '.tag_name')"
curl -fL -o "foundryvtt-docker-compose-base-${LATEST_TAG}.tar.gz" \
  "https://github.com/p4535992/foundryvtt-docker-compose-base/archive/refs/tags/${LATEST_TAG}.tar.gz"
```

If `jq` is not installed, use the browser method from this section.

## 4. Extract and Enter the Project Folder
Suggested target path:
- `/opt/FOLDER_WHERE_IS_THE_DOCKER_COMPOSE`

Note:
- `/opt` is a standard directory available on Linux systems.
- This path is only a suggestion, not a mandatory requirement.

If you downloaded the `tar.gz` archive:

```sh
sudo mkdir -p /opt/FOLDER_WHERE_IS_THE_DOCKER_COMPOSE
sudo tar -xzf foundryvtt-docker-compose-base-*.tar.gz -C /opt/FOLDER_WHERE_IS_THE_DOCKER_COMPOSE
cd /opt/FOLDER_WHERE_IS_THE_DOCKER_COMPOSE/foundryvtt-docker-compose-base-*
```

If you downloaded the `zip`, extract it and `cd` into the extracted folder.

## 5. Create the Environment File
```sh
cp .env.sample .env
```

Edit `.env` and fill all required values (DuckDNS, SWAG, Foundry, PostgreSQL, backup settings).
For a full variable matrix (`Name`, `Purpose`, `Default`), see `README.md` in section `Environment Variables (.env)`.

## 6. Prepare Folders and Linux Permissions
Run the permission script before first start:

```sh
chmod +x ./foundryspiritchangepermission.sh
sudo ./foundryspiritchangepermission.sh
```

What this script does:
- Creates missing bind-mount folders under `./etc` and `./backups`.
- Applies ownership and mode for Foundry, PostgreSQL, relay, SWAG, and backup paths.
- Supports multiple instances following `foundryNN` / `foundryNNdb` naming.

## 7. Validate Docker Compose
```sh
docker compose config
```

Fix any reported variable or path issue before starting containers.

## 8. Start the Stack
```sh
docker compose up -d --build
```

Or use helper script:

```sh
./start_all.sh
```

## 9. Verify Services
```sh
docker compose ps
docker compose logs -f
```

Check at least:
- `foundry01` is running.
- `foundry01db` is healthy.
- `swag` is running and bound to ports 80/443 (or your configured ports).

## 10. Stop Services
```sh
docker compose down --remove-orphans
```

Or use helper script:

```sh
./down_all.sh
```

## 11. Update to a New Release
1. Backup `./etc`, `.env`, and `./backups`.
2. Download and extract the new release.
3. Restore your `.env` if needed.
4. Re-run permissions:

```sh
sudo ./foundryspiritchangepermission.sh
```

5. Start again:

```sh
docker compose up -d --build
```
