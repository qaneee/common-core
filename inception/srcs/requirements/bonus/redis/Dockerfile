FROM debian:bookworm

RUN apt-get update \
 && apt-get install -y --no-install-recommends redis-server \
 && rm -rf /var/lib/apt/lists/*

COPY conf/redis.conf /etc/redis/redis.conf
RUN mkdir -p /var/lib/redis && chown -R redis:redis /var/lib/redis /etc/redis

USER redis
EXPOSE 6379

ENTRYPOINT ["redis-server", "/etc/redis/redis.conf"]
