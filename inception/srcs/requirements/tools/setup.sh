#!/usr/bin/env bash
set -euo pipefail

as_root() { if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi; }

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
ENV_FILE="$ROOT/srcs/.env"
SECRETS_DIR="$ROOT/secrets"

if [ ! -f "$ENV_FILE" ]; then
	login="${LOGIN:-arvardan}"
	sed "s/__LOGIN__/${login}/g" "$ROOT/srcs/.env.example" > "$ENV_FILE"
	echo "[setup] created srcs/.env for login '${login}'"
fi

if grep -q '__LOGIN__' "$ENV_FILE"; then
	echo "[setup] ERROR: srcs/.env still contains the __LOGIN__ placeholder" >&2
	echo "[setup] fix it with: sed -i 's/__LOGIN__/<your_login>/g' srcs/.env" >&2
	echo "[setup] or delete srcs/.env and run make again to recreate it" >&2
	exit 1
fi

get() { { grep -E "^$1=" "$ENV_FILE" || true; } | head -n1 | cut -d= -f2-; }
LOGIN_VAL="$(get LOGIN)"
DOMAIN="$(get DOMAIN_NAME)"
for key in LOGIN DOMAIN_NAME MYSQL_DATABASE MYSQL_USER WP_TITLE WP_ADMIN_USER WP_ADMIN_EMAIL WP_USER WP_USER_EMAIL FTP_USER; do
	if [ -z "$(get "$key")" ]; then
		echo "[setup] ERROR: $key is missing in srcs/.env (compare with srcs/.env.example)" >&2
		exit 1
	fi
done

mkdir -p "$SECRETS_DIR"
for s in db_password db_root_password wp_admin_password wp_user_password ftp_password; do
	if [ ! -s "$SECRETS_DIR/$s.txt" ]; then
		openssl rand -hex 12 > "$SECRETS_DIR/$s.txt"
		chmod 600 "$SECRETS_DIR/$s.txt"
		echo "[setup] generated secrets/$s.txt"
	fi
done

cat > "$SECRETS_DIR/credentials.txt" <<CRED
Site            : https://${DOMAIN}
WP admin login  : $(get WP_ADMIN_USER) / $(cat "$SECRETS_DIR/wp_admin_password.txt")
WP author login : $(get WP_USER) / $(cat "$SECRETS_DIR/wp_user_password.txt")
DB user         : $(get MYSQL_USER) / $(cat "$SECRETS_DIR/db_password.txt")
DB root         : root / $(cat "$SECRETS_DIR/db_root_password.txt")
FTP login       : $(get FTP_USER) / $(cat "$SECRETS_DIR/ftp_password.txt")
CRED
chmod 600 "$SECRETS_DIR/credentials.txt"

DATA="/home/${LOGIN_VAL}/data"
for d in mariadb wordpress backup; do
	if [ ! -d "$DATA/$d" ]; then
		mkdir -p "$DATA/$d" 2>/dev/null || as_root mkdir -p "$DATA/$d"
		echo "[setup] created $DATA/$d"
	fi
done

if ! awk -v d="$DOMAIN" '$1 !~ /^#/ { for (i = 2; i <= NF; i++) if ($i == d) found = 1 } END { exit !found }' /etc/hosts; then
	echo "127.0.0.1 ${DOMAIN}" | as_root tee -a /etc/hosts >/dev/null
	echo "[setup] added '127.0.0.1 ${DOMAIN}' to /etc/hosts"
fi
