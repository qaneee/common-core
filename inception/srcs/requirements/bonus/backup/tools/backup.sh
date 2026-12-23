#!/bin/bash
set -euo pipefail
umask 077
. /etc/backup.env

FILE="/backups/${MYSQL_DATABASE}_$(date +%Y%m%d_%H%M%S).sql.gz"
MYSQL_PWD="$(cat /run/secrets/db_password)" mariadb-dump -h mariadb -P "$MYSQL_PORT" -u "$MYSQL_USER" \
	"$MYSQL_DATABASE" | gzip > "$FILE" \
	|| { rm -f "$FILE"; echo "[backup] FAILED"; exit 1; }
echo "[backup] saved $FILE"

ls -1t /backups/*.sql.gz | tail -n +8 | xargs -r rm -f
