# Pawabase Postgres

The database of a [Pawabase](https://github.com/Pawabase/pawabase) project: Postgres 16 with pgvector and the standard extensions.

- **Small**: about 96 MB to download. The programs of `pgvector/pgvector:pg16`, without a compiler, Perl and a package manager.
- **Works like the official image**: the same environment variables, data folder and `/docker-entrypoint-initdb.d`. Data made with `postgres:16` or `pgvector/pgvector:pg16` on Debian 13 opens as it is.
- **Point in time recovery built in**: WAL-G, Litestream and the program that runs them, used when a project keeps its history.

There is no JIT compiler in it, so run it with `jit=off`. There is no package manager either: to add extensions, use the official image.

```sh
docker run -e POSTGRES_PASSWORD=secret -v data:/var/lib/postgresql/data pawabase/postgres postgres -c jit=off
```
