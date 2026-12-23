FROM debian:bookworm

RUN apt-get update \
 && apt-get install -y --no-install-recommends cron mariadb-client \
 && rm -rf /var/lib/apt/lists/*

COPY tools/backup.sh /usr/local/bin/backup.sh
COPY tools/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/backup.sh /usr/local/bin/entrypoint.sh \
 && echo '0 * * * * root /usr/local/bin/backup.sh > /proc/1/fd/1 2>&1' > /etc/cron.d/backup \
 && chmod 644 /etc/cron.d/backup

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
