# Developer documentation

## 1. Prerequisites

* A Linux VM (project requirement) - Debian 13 recommended
* Docker Engine >= 24 with the Compose v2 plugin (`docker compose version`)
* `make`, `openssl`, `sudo`, `git`
* Your user in the `docker` group (`sudo usermod -aG docker $USER`, then re-login)

## 2. Set up from scratch

```bash
git clone <repo> inception && cd inception
make                       # login defaults to arvardan; or: make LOGIN=<your42login>
```
`make` runs `srcs/requirements/tools/setup.sh`, which (idempotently):

1. creates `srcs/.env` from `srcs/.env.example` (replacing `__LOGIN__` with `LOGIN`, default `arvardan`);
2. generates random passwords in `secrets/*.txt` and a summary in `secrets/credentials.txt`;
3. creates `/home/<login>/data/mariadb`, `/home/<login>/data/wordpress` and `/home/<login>/data/backup` (uses `sudo` if needed);
4. adds `127.0.0.1 <login>.42.fr` to `/etc/hosts`.

Configuration files:

| File | Content |
|---|---|
| `srcs/.env` | domain, usernames, database name, ports (no passwords) |
| `secrets/*.txt` | one password per file, mounted at `/run/secrets/<name>` |
| `srcs/docker-compose.yml` | services, volumes, network, secrets |

Never commit `srcs/.env` or `secrets/` (already in `.gitignore`).

## 3. Build and run

| Command | Effect |
|---|---|
| `make` / `make up` | `docker compose up -d --build` for nginx, wordpress, mariadb |
| `make bonus` | same + `--profile bonus` (redis, ftp, static-site, adminer, backup); redis is started first, then WordPress gets `WP_REDIS_HOST=redis` |
| `make ps`, `make logs` | status / follow logs |
| `make stop`, `make start` | stop all containers / start the mandatory ones again (bonus containers are removed; use `make bonus` to bring them back) |
| `make down` | remove containers and network |
| `make clean` | `down -v --rmi all` |
| `make fclean` | `clean` + delete `/home/<login>/data/*` |
| `make re` | `fclean` then `all` |

Useful raw commands:

```bash
docker compose -p inception -f srcs/docker-compose.yml --env-file srcs/.env ps
docker exec -it mariadb mariadb -u root -p              # root password: secrets/db_root_password.txt
docker exec -it wordpress wp --allow-root --path=/var/www/html user list
docker exec -it nginx nginx -t
docker volume inspect mariadb_data wordpress_data
docker network inspect inception
```

## 4. Changing a port (defense exercise)

Edit `srcs/.env` (`NGINX_PORT`, `PHP_FPM_PORT` or `MYSQL_PORT`), then `make down && make` (or `make bonus`). Entrypoints regenerate the NGINX/php-fpm configuration and WordPress updates its `home`/`siteurl`. With `NGINX_PORT=4443`, browse to `https://<login>.42.fr:4443`.

## 5. Data storage and persistence

| Data | Container path | Docker volume | Host path |
|---|---|---|---|
| Database | `/var/lib/mysql` | `mariadb_data` | `/home/<login>/data/mariadb` |
| WordPress files (core, themes, plugins, uploads) | `/var/www/html` | `wordpress_data` | `/home/<login>/data/wordpress` |
| *Bonus* database dumps | `/backups` | `backup_data` | `/home/<login>/data/backup` |

The volumes use the `local` driver with `type: none, o: bind, device: <host path>`: Docker manages them as named volumes while the data stays in `/home/<login>/data`. Data survives `make down`, container re-creation, and a VM reboot. It is deleted only by `make fclean` (or manual removal). Entrypoints check for existing data (`wp-config.php`, the database directory) so a restart never re-initialises anything.

## 6. Design notes

* Base image: `debian:bookworm` (penultimate stable). No `latest` tags; locally built images are tagged `<service>:1.0`.
* `restart: unless-stopped` on every service.
* No infinite loops: the only loops in scripts are bounded `seq 1 N` waits.
* `mariadb` has a healthcheck; `wordpress` waits for it (`depends_on: service_healthy`) and also polls the DB itself.
* Bonus ports: FTP 21 + 21000-21010 (passive), static site 8081, Adminer 8080 (log in with server `mariadb`, user `MYSQL_USER`).
* Backup (service of choice): `cron -f` is PID 1 and runs `backup.sh` every hour (`mariadb-dump | gzip`, 7 newest kept); a first dump is taken at start. Dumps are mode 600 (root only). Restore: `sudo gunzip -c <file> | docker exec -i -e MYSQL_PWD="$(cat secrets/db_root_password.txt)" mariadb mariadb -u root wordpress`.
* FTP from another machine: set `FTP_PASV_ADDRESS` in `srcs/.env` to the address the client uses.
