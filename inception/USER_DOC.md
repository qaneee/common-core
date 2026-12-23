# User documentation

## What the stack provides

| Service | What it does | How you reach it |
|---|---|---|
| NGINX | HTTPS front door (TLS 1.2/1.3) | `https://<login>.42.fr` (port 443) |
| WordPress + php-fpm | The website and its admin panel | through NGINX |
| MariaDB | Database for WordPress | internal only |
| *Bonus* Redis | WordPress cache | internal only |
| *Bonus* FTP | File access to the WordPress files, TLS required (FTPS) | `ftp://<login>.42.fr:21` with "explicit FTP over TLS" |
| *Bonus* Static site | Resume website | `http://localhost:8081` |
| *Bonus* Adminer | Database web UI | `http://localhost:8080` |
| *Bonus* Backup | Hourly database dump (7 newest kept) | `/home/<login>/data/backup` |

## Start and stop

```bash
make                 # build + start the mandatory stack (login defaults to arvardan; override once with make LOGIN=<login>)
make bonus           # mandatory stack + bonus services
make stop            # pause containers (data kept)
make start           # resume the mandatory containers (use make bonus for the bonus ones)
make down            # remove containers (data kept in /home/<login>/data)
make fclean          # DANGER: also deletes images and all site data
```

## Access the website and the admin panel

1. Make sure `<login>.42.fr` points to the machine: `grep 42.fr /etc/hosts` should show `127.0.0.1 <login>.42.fr` (the Makefile adds it).
2. Website: **https://\<login\>.42.fr**: your browser warns about the self-signed certificate; accept it.
3. Admin panel: **https://\<login\>.42.fr/wp-admin**: log in with the administrator account.
4. `http://` (port 80) is intentionally not served.

## Credentials

* Non-confidential settings (domain, usernames, ports): `srcs/.env`
* Passwords: one file each in `secrets/` (`db_password.txt`, `db_root_password.txt`, `wp_admin_password.txt`, `wp_user_password.txt`, `ftp_password.txt`)
* Summary of all logins: `secrets/credentials.txt`
* These files are git-ignored. To change a password after the first start you must also change it inside WordPress/MariaDB (e.g. WP admin → Users) or wipe the data with `make fclean`.

Two WordPress accounts exist: an administrator (`<login>_boss`) and an author (`<login>_author`).

## Check that everything runs

```bash
docker compose -f srcs/docker-compose.yml ps        # all services "Up" (mariadb "healthy")
docker network ls | grep inception
docker volume ls                                    # mariadb_data, wordpress_data, backup_data
curl -kI https://<login>.42.fr                      # HTTP/1.1 200 (or 301/302)
curl -I http://<login>.42.fr                        # must FAIL (connection refused)
docker logs nginx | tail                            # access log lines
docker exec backup backup.sh                        # bonus: take a database backup now
sudo ls -l /home/<login>/data/backup                # bonus: the .sql.gz dumps (root-only, mode 600)
```
