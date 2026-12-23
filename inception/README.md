*This project has been created as part of the 42 curriculum by arvardan.*

# Inception

## Description

Inception is a system-administration project: a small web infrastructure built **from scratch with Docker Compose inside a virtual machine**. Every service runs in its own container, built from our own Dockerfiles on top of `debian:bookworm` (the penultimate stable Debian; Debian 13 *trixie* is the current stable). No pre-built service image is pulled from Docker Hub.

**Mandatory services**

| Service | Role |
|---|---|
| `nginx` | The only entry point of the stack: HTTPS on port 443, TLSv1.2/TLSv1.3 only, self-signed certificate |
| `wordpress` | WordPress + php-fpm (no web server inside), installed and configured automatically with WP-CLI |
| `mariadb` | MariaDB database (no web server inside) |

Plus two named volumes (database, website files; the backup bonus adds a third) stored under `/home/<login>/data` on the host, a dedicated bridge network (`inception`), Docker secrets for every password, and a `.env` file for the non-confidential settings.

**Bonus services** (started with `make bonus`)

| Service | Role | Access |
|---|---|---|
| `redis` | Object cache for WordPress (Redis Object Cache plugin) | internal only |
| `ftp` | vsftpd server pointing at the WordPress volume, TLS required (FTPS) | port 21 (+ passive 21000-21010) |
| `static-site` | Static resume website (HTML/CSS, own NGINX container) | http://localhost:8081 |
| `adminer` | Web UI for MariaDB | http://localhost:8080 |
| `backup` | Service of choice: hourly `mariadb-dump` of the WordPress database (keeps the 7 newest) | `/home/<login>/data/backup` |

```
 browser ──443/TLS──► [ nginx ] ──FastCGI :9000──► [ wordpress + php-fpm ] ──SQL :3306──► [ mariadb ]
                          │                              │  ▲                                  │
                          └── wordpress_data (ro) ◄──────┘  └─ ftp (rw)                       mariadb_data
                    network "inception" (bridge)       redis (cache)      adminer, backup ─► mariadb
```

### Project sources and design choices

* `Makefile`: entry point: prepares secrets/data directories and drives `docker compose`.
* `srcs/docker-compose.yml`: services, volumes, network, secrets, restart policy.
* `srcs/requirements/<service>/`: one `Dockerfile`, `conf/` and `tools/` (entrypoint scripts) per service; `bonus/` holds the extra services.
* `srcs/requirements/tools/setup.sh`: idempotent preparation script (creates `.env`, random secrets, data folders, hosts entry).
* Each entrypoint ends with `exec <daemon>` so the real daemon is PID 1 (clean signal handling, no `tail -f`, no `sleep infinity`, no background processes).
* WordPress is installed on first start with WP-CLI, and the entrypoint is idempotent: restarting never reinstalls.
* MariaDB is initialised with `mysqld --bootstrap` (foreground, no temporary background server).
* Every service port that may be changed during the defense (`NGINX_PORT`, `PHP_FPM_PORT`, `MYSQL_PORT`) is a variable in `srcs/.env`.

### Virtual Machines vs Docker

A VM virtualizes hardware: each VM boots a complete guest kernel and OS (GBs of disk, tens of seconds to boot, strong isolation through the hypervisor). A container is an ordinary process isolated with Linux namespaces and limited with cgroups; it shares the host kernel, starts in milliseconds and weighs MBs. Docker is therefore far lighter and more reproducible (an image is a recipe), while a VM isolates better and can run a different kernel/OS. Here the VM provides the "machine" and Docker provides lightweight per-service isolation inside it.

### Secrets vs Environment Variables

Environment variables are convenient but leak easily (`docker inspect`, `/proc/<pid>/environ`, logs, child processes). Docker secrets are files mounted read-only in `/run/secrets/<name>` (in-memory tmpfs inside the container) that only the services declaring them can read. We keep non-confidential settings (domain, usernames, ports) in `srcs/.env` and **all passwords in `secrets/*.txt`**; both are git-ignored.

### Docker Network vs Host Network

With `network_mode: host` a container shares the host's network stack: no isolation, port clashes, and every port it opens is exposed. A user-defined bridge network gives containers a private subnet with built-in DNS (`wordpress` resolves to the container's IP), isolation from other stacks, and only explicitly published ports (here just 443) reach the outside. Host networking and `links:` are forbidden by the subject.

### Docker Volumes vs Bind Mounts

A bind mount maps an arbitrary host path into a container and depends on the host's layout and permissions. A named volume is managed by Docker (created, listed, inspected, removed with `docker volume ...`), independent of the host path. The subject requires named volumes whose data sits in `/home/<login>/data`; we declare them with the `local` driver and `driver_opts` (`type: none`, `o: bind`, `device: /home/<login>/data/...`), so they are real named volumes (visible in `docker volume ls`) while their data lives at the required place.

## Instructions

Prerequisites: a Debian/Ubuntu VM with Docker Engine + the Compose plugin, `make`, `openssl`, and `sudo`.

```bash
git clone <repository-url> inception && cd inception
make                     # creates srcs/.env, secrets, data folders, hosts entry (first run), then builds + starts the mandatory stack
make bonus               # mandatory stack + redis, ftp, static-site, adminer, backup
make down                # stop and remove containers
make fclean              # also remove images, volumes and host data
```

Open **https://arvardan.42.fr** (accept the self-signed certificate warning). Credentials are in `secrets/credentials.txt`. See `USER_DOC.md` and `DEV_DOC.md` for details.

## Resources

* Docker documentation: https://docs.docker.com (Dockerfile best practices, Compose file reference, secrets, volumes, networking)
* Debian releases: https://www.debian.org/releases/
* NGINX docs (`ngx_http_ssl_module`, `ngx_http_fastcgi_module`): https://nginx.org/en/docs/
* PHP-FPM: https://www.php.net/manual/en/install.fpm.php
* MariaDB Knowledge Base: https://mariadb.com/kb/
* WP-CLI handbook: https://make.wordpress.org/cli/handbook/
* cron / `mariadb-dump`: `man cron`, https://mariadb.com/kb/en/mariadb-dump/
* Redis Object Cache plugin: https://wordpress.org/plugins/redis-cache/
* vsftpd manual: `man vsftpd.conf`
* Adminer: https://www.adminer.org
* Article on PID 1 in containers and signal handling (Docker docs: "Run multiple processes in a container")

**Use of AI.** An AI assistant was used to (1) explain Docker/NGINX/php-fpm/TLS/MariaDB concepts, (2) draft the documentation files, and (3) review the work against the subject.
