#!/bin/bash
set -eu

DB_PASS="$(cat /run/secrets/db_password)"
ROOT_PASS="$(cat /run/secrets/db_root_password)"
PORT="${MYSQL_PORT:-3306}"

case "${DB_PASS}${ROOT_PASS}" in
	*\'* | *\\*)
		echo "[mariadb] ERROR: passwords in secrets/ must not contain a quote or a backslash"
		exit 1
		;;
esac

mkdir -p /run/mysqld
chown -R mysql:mysql /run/mysqld /var/lib/mysql

if [ ! -d /var/lib/mysql/mysql ]; then
	echo "[mariadb] initialising data directory"
	mariadb-install-db --user=mysql --datadir=/var/lib/mysql \
		--skip-test-db --auth-root-authentication-method=normal >/dev/null
fi

echo "[mariadb] ensuring database ${MYSQL_DATABASE} and user ${MYSQL_USER}"
mysqld --user=mysql --bootstrap --skip-networking <<SQL || echo "[mariadb] WARNING: user/password setup failed (see error above), WordPress may be refused"
FLUSH PRIVILEGES;
DROP USER IF EXISTS ''@'localhost';
DROP USER IF EXISTS ''@'$(hostname)';
CREATE DATABASE IF NOT EXISTS \`${MYSQL_DATABASE}\` CHARACTER SET utf8mb4;
CREATE USER IF NOT EXISTS '${MYSQL_USER}'@'%' IDENTIFIED BY '${DB_PASS}';
ALTER USER '${MYSQL_USER}'@'%' IDENTIFIED BY '${DB_PASS}';
GRANT ALL PRIVILEGES ON \`${MYSQL_DATABASE}\`.* TO '${MYSQL_USER}'@'%';
ALTER USER IF EXISTS 'root'@'localhost' IDENTIFIED BY '${ROOT_PASS}';
FLUSH PRIVILEGES;
SQL

exec mysqld --user=mysql --port="${PORT}"
