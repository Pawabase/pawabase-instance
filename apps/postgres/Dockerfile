# The project's database: Postgres 16 with pgvector, and what keeps its history (recovery/, WAL-G, Litestream), without the rest a Debian Postgres brings.
# Built from the repository root: docker build -f apps/postgres/Dockerfile .
#
# Nothing is compiled here: the programs are the ones of pgvector/pgvector:pg16, taken out with the libraries they load. The base must stay the Debian
# that image is made on: a text index is only right for the C library it was built with.
FROM scratch AS tools-amd64
ADD --checksum=sha256:5dac31ca337fda10a0e22cf722ee751cd64d4b972fb99fe3cedac1f73f5a2fa4 https://github.com/wal-g/wal-g/releases/download/v3.0.10/wal-g-pg-22.04-amd64.tar.gz /wal-g.tgz
ADD --checksum=sha256:c6bf22d41d4d33a1b7bdcab72babba74f412d20b3404ac4079dd32902c914cb6 https://github.com/benbjohnson/litestream/releases/download/v0.5.21/litestream-0.5.21-linux-x86_64.tar.gz /litestream.tgz
FROM scratch AS tools-arm64
ADD --checksum=sha256:d1b720fc1f6f716939fbf29c32b755994dd96a9b374de03cdab607d036bfaea7 https://github.com/wal-g/wal-g/releases/download/v3.0.10/wal-g-pg-22.04-aarch64.tar.gz /wal-g.tgz
ADD --checksum=sha256:9633042e7586712b44412c8e4326175cb27ffd23f44696a2cea82100685be066 https://github.com/benbjohnson/litestream/releases/download/v0.5.21/litestream-0.5.21-linux-arm64.tar.gz /litestream.tgz
FROM tools-${TARGETARCH} AS tools

FROM debian:trixie-slim AS base

FROM pgvector/pgvector:pg16 AS full
RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends python3 ca-certificates binutils >/dev/null
COPY --from=tools / /tmp/
RUN tar xzf /tmp/wal-g.tgz -C /tmp && install -m 755 /tmp/wal-g-pg-* /usr/local/bin/wal-g && tar xzf /tmp/litestream.tgz -C /usr/local/bin --no-same-owner litestream \
    && strip /usr/local/bin/wal-g /usr/local/bin/litestream
COPY --from=base / /base
COPY apps/postgres/slim.sh /slim.sh
RUN bash /slim.sh /base /out

FROM scratch
COPY --from=full /out /
ENV LANG=en_US.utf8 PG_MAJOR=16 PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/usr/lib/postgresql/16/bin PGDATA=/var/lib/postgresql/data \
    PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1
RUN install -d -o postgres -g postgres -m 3777 /var/run/postgresql && install -d -o postgres -g postgres -m 1777 /var/lib/postgresql/data \
    && install -d -o postgres -g postgres /var/lib/postgresql /var/log/postgresql && mkdir -p /docker-entrypoint-initdb.d && ldconfig \
    && postgres --version && python3 -c 'import sqlite3, ssl, json, subprocess, threading, urllib.request' && wal-g --version && litestream version
COPY apps/postgres/recovery /srv/recovery
COPY --chmod=755 apps/postgres/recovery.sh /usr/local/bin/recovery
VOLUME /var/lib/postgresql/data
ENTRYPOINT ["docker-entrypoint.sh"]
STOPSIGNAL SIGINT
EXPOSE 5432
CMD ["postgres"]
