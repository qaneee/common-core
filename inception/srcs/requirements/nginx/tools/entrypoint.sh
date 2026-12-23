#!/bin/bash
set -eu

: "${DOMAIN_NAME:?DOMAIN_NAME is required}"
NGX_PORT="${NGINX_PORT:-443}"
FPM_PORT="${PHP_FPM_PORT:-9000}"
SSL_DIR=/etc/nginx/ssl

mkdir -p "$SSL_DIR"
if [ ! -f "$SSL_DIR/server.crt" ]; then
	echo "[nginx] generating self-signed certificate for ${DOMAIN_NAME}"
	openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
		-keyout "$SSL_DIR/server.key" -out "$SSL_DIR/server.crt" \
		-subj "/C=AM/ST=Yerevan/L=Yerevan/O=42/OU=Inception/CN=${DOMAIN_NAME}" \
		-addext "subjectAltName=DNS:${DOMAIN_NAME}" 2>/dev/null
fi

if [ "$NGX_PORT" = "443" ]; then HTTP_HOST_VAL='$host'; else HTTP_HOST_VAL="\$host:${NGX_PORT}"; fi

sed -e "s/__DOMAIN_NAME__/${DOMAIN_NAME}/g" \
    -e "s/__HTTP_HOST__/${HTTP_HOST_VAL}/g" \
    -e "s/__NGINX_PORT__/${NGX_PORT}/g" \
    -e "s/__PHP_FPM_PORT__/${FPM_PORT}/g" \
    /etc/nginx/nginx.conf.template > /etc/nginx/nginx.conf

exec nginx -g 'daemon off;'
