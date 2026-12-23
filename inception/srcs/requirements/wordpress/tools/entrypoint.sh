#!/bin/bash
set -euo pipefail

WP_PATH=/var/www/html
WP="wp --path=${WP_PATH} --allow-root"
DB_PASS="$(cat /run/secrets/db_password)"
WP_ADMIN_PASS="$(cat /run/secrets/wp_admin_password)"
WP_USER_PASS="$(cat /run/secrets/wp_user_password)"
FPM_PORT="${PHP_FPM_PORT:-9000}"
DB_PORT="${MYSQL_PORT:-3306}"
NGX_PORT="${NGINX_PORT:-443}"

wait_for() {
	for _ in $(seq 1 "$3"); do
		if (exec 3<>"/dev/tcp/$1/$2") 2>/dev/null; then return 0; fi
		sleep 1
	done
	return 1
}

if [ "$NGX_PORT" = "443" ]; then SITE_URL="https://${DOMAIN_NAME}"; else SITE_URL="https://${DOMAIN_NAME}:${NGX_PORT}"; fi

sed -i "s|^listen = .*|listen = ${FPM_PORT}|" /etc/php/8.2/fpm/pool.d/www.conf

echo "[wordpress] waiting for MariaDB on mariadb:${DB_PORT}"
wait_for mariadb "$DB_PORT" 90 || { echo "MariaDB unreachable"; exit 1; }
ok=0
for _ in $(seq 1 30); do
	if MYSQL_PWD="$DB_PASS" mariadb -h mariadb -P "$DB_PORT" -u"$MYSQL_USER" "$MYSQL_DATABASE" -e 'SELECT 1' >/dev/null 2>&1; then ok=1; break; fi
	sleep 1
done
[ "$ok" = 1 ] || { echo "MariaDB credentials rejected"; exit 1; }

chown www-data:www-data "$WP_PATH"

if [ ! -f "$WP_PATH/wp-load.php" ]; then
	echo "[wordpress] downloading WordPress"
	$WP core download
fi

if [ ! -f "$WP_PATH/wp-config.php" ]; then
	echo "[wordpress] creating wp-config.php"
	$WP config create --dbname="$MYSQL_DATABASE" --dbuser="$MYSQL_USER" \
		--dbpass="$DB_PASS" --dbhost="mariadb:${DB_PORT}" --skip-check
fi

$WP config set DB_NAME "$MYSQL_DATABASE" --quiet
$WP config set DB_USER "$MYSQL_USER" --quiet
$WP config set DB_HOST "mariadb:${DB_PORT}" --quiet
$WP config set DB_PASSWORD "$DB_PASS" --quiet

$WP config delete WP_REDIS_GRACEFUL --quiet 2>/dev/null || true
case "${WP_REDIS_HOST:-}" in
	*[!A-Za-z0-9._-]*)
		echo "[wordpress] WARNING: invalid WP_REDIS_HOST '${WP_REDIS_HOST}', starting without Redis"
		WP_REDIS_HOST=""
		;;
esac
if [ -n "${WP_REDIS_HOST:-}" ]; then
	$WP config set WP_REDIS_HOST "$WP_REDIS_HOST" --quiet
	$WP config set WP_REDIS_PORT 6379 --raw --quiet
	$WP config set WP_REDIS_DISABLED "! ((\$redis_sock = @fsockopen('${WP_REDIS_HOST}', 6379, \$redis_errno, \$redis_errstr, 0.2)) && stream_set_timeout(\$redis_sock, 0, 200000) && fwrite(\$redis_sock, \"PING\\r\\n\") && fgets(\$redis_sock) === \"+PONG\\r\\n\")" --raw --quiet
	echo "[wordpress] waiting for Redis on ${WP_REDIS_HOST}:6379"
	wait_for "$WP_REDIS_HOST" 6379 5 \
		|| echo "[wordpress] WARNING: redis not reachable yet, the cache turns on by itself once it is"
else
	rm -f "$WP_PATH/wp-content/object-cache.php"
	$WP config set WP_CACHE false --raw --quiet
	$WP config set WP_REDIS_DISABLED true --raw --quiet
fi

if ! $WP core is-installed 2>/dev/null; then
	echo "[wordpress] installing site ${SITE_URL}"
	$WP core install --url="$SITE_URL" --title="$WP_TITLE" \
		--admin_user="$WP_ADMIN_USER" --admin_password="$WP_ADMIN_PASS" \
		--admin_email="$WP_ADMIN_EMAIL" --skip-email
fi

if ! $WP option get inception_defaults >/dev/null 2>&1; then
	echo "[wordpress] applying default settings (once)"
	$WP option update comment_moderation 0 >/dev/null
	$WP option update comment_previously_approved 0 >/dev/null
	$WP option add inception_defaults 1 >/dev/null
fi

if ! $WP user get "$WP_USER" >/dev/null 2>&1; then
	echo "[wordpress] creating user ${WP_USER}"
	$WP user create "$WP_USER" "$WP_USER_EMAIL" --role=author --user_pass="$WP_USER_PASS"
fi

$WP option update home "$SITE_URL" >/dev/null
$WP option update siteurl "$SITE_URL" >/dev/null

if [ -n "${WP_REDIS_HOST:-}" ]; then
	echo "[wordpress] configuring Redis cache on ${WP_REDIS_HOST}"
	$WP config set WP_CACHE true --raw --quiet
	$WP plugin is-installed redis-cache 2>/dev/null || $WP plugin install redis-cache \
		|| echo "[wordpress] WARNING: could not install the redis-cache plugin"
	$WP plugin activate redis-cache 2>/dev/null || true
	$WP redis enable --force 2>/dev/null || echo "[wordpress] WARNING: could not enable redis object cache"
else
	$WP plugin deactivate redis-cache --quiet 2>/dev/null || true
fi

chown -R www-data:www-data "$WP_PATH"

echo "[wordpress] starting php-fpm on port ${FPM_PORT}"
exec php-fpm8.2 -F
