FROM debian:bookworm

ARG WP_CLI_VERSION=2.12.0

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      php8.2-fpm php8.2-mysql php8.2-curl php8.2-gd php8.2-mbstring \
      php8.2-xml php8.2-zip php8.2-intl php-redis \
      mariadb-client curl ca-certificates \
 && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL -o /usr/local/bin/wp \
      "https://github.com/wp-cli/wp-cli/releases/download/v${WP_CLI_VERSION}/wp-cli-${WP_CLI_VERSION}.phar" \
 && chmod +x /usr/local/bin/wp

COPY conf/www.conf /etc/php/8.2/fpm/pool.d/www.conf
COPY conf/php-extra.ini /etc/php/8.2/mods-available/zz-inception.ini
RUN phpenmod zz-inception \
 && sed -i 's|^;\?error_log = .*|error_log = /proc/self/fd/2|' /etc/php/8.2/fpm/php-fpm.conf \
 && mkdir -p /run/php /var/www/html \
 && chown www-data:www-data /var/www/html

COPY tools/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

WORKDIR /var/www/html
EXPOSE 9000

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
