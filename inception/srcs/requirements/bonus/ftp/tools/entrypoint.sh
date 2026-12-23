#!/bin/bash
set -eu

FTP_USER="${FTP_USER:-ftpuser}"
FTP_PASS="$(cat /run/secrets/ftp_password)"
FTP_HOME=/var/www/html

if ! id "$FTP_USER" >/dev/null 2>&1; then
	useradd -K UID_MIN=1 -o -u 33 -g www-data -d "$FTP_HOME" -M -s /bin/bash "$FTP_USER"
fi
echo "${FTP_USER}:${FTP_PASS}" | chpasswd

mkdir -p /etc/ssl/vsftpd
if [ ! -f /etc/ssl/vsftpd/vsftpd.crt ]; then
	openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
		-keyout /etc/ssl/vsftpd/vsftpd.key -out /etc/ssl/vsftpd/vsftpd.crt \
		-subj "/C=AM/O=42/OU=Inception/CN=${DOMAIN_NAME:-localhost}" 2>/dev/null
	chmod 600 /etc/ssl/vsftpd/vsftpd.key
fi

sed "s/__PASV_ADDRESS__/${FTP_PASV_ADDRESS:-127.0.0.1}/" /etc/vsftpd.conf.template > /etc/vsftpd.conf

exec vsftpd /etc/vsftpd.conf
