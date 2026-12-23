#!/bin/bash
set -eu

PORT="${MYSQL_PORT:-3306}"
printf 'MYSQL_DATABASE=%s\nMYSQL_USER=%s\nMYSQL_PORT=%s\n' \
	"$MYSQL_DATABASE" "$MYSQL_USER" "$PORT" > /etc/backup.env

chmod 600 /backups/*.sql.gz 2>/dev/null || true

echo "[backup] waiting for the WordPress tables"
ready=0
for _ in $(seq 1 60); do
	if MYSQL_PWD="$(cat /run/secrets/db_password)" mariadb -h mariadb -P "$PORT" -u "$MYSQL_USER" \
		"$MYSQL_DATABASE" -e 'SELECT 1 FROM wp_options LIMIT 1' >/dev/null 2>&1; then
		ready=1
		break
	fi
	sleep 2
done
[ "$ready" = 1 ] || echo "[backup] WARNING: WordPress tables not found after 120s, this first dump may be empty"

/usr/local/bin/backup.sh || echo "[backup] first backup failed, cron will retry every hour"

exec cron -f
