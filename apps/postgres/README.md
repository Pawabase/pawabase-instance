# Postgres

The project's database: Postgres 16 with pgvector, and the tools that keep its history. The programs come from `pgvector/pgvector:pg16`, and `slim.sh`
takes them out with only the libraries they load, so the image is 96 MB to download, from 171.

- **Security updates**: raise the version in `release.json` and in `compose.yml`, and release it. The build takes the newest `pg16`.
- **The Debian release must stay the same** as the one existing databases were made on. Text indexes depend on its C library: on another one (or on
  Alpine) they have to be rebuilt.
- The version is written in `compose.yml`, not in `versions.env`, so it changes only with a `deploy` release: a new one restarts the database.

# Recovery

Keeps every change of a project's database, so the project can go back to any minute of the last days. It is this same image with another job, in a container of its own beside the project,
only on projects that have it on: a restore stops the database, and this has to go on. On Pawabase Cloud it comes with the paid plans.

| | Postgres | SQLite |
|---|---|---|
| What reads the changes | `pg_receivewal`, over a replication slot | Litestream |
| What sends them | WAL-G, once a minute | Litestream, once a minute |
| A full copy | once a day | once a day |
| Goes back to | any second | any minute |
| Memory, when idle | about 45 MB | about 20 MB |

The Functions service's own SQLite file is kept either way. Uploaded files and request logs are not part of it.

## Histories

A **history** is one unbroken stretch: a full copy and every change after it. A restore ends the one it was made from and begins another, and so do a move
from SQLite to Postgres, putting a daily backup back on SQLite, and a gap (the store could not be reached until Postgres had 2 GB waiting). Ended ones
are kept for as long as the project's days, which is how a restore is undone: go back to the moment just before it.

## A restore

1. The past is rebuilt beside the running project: the last full copy before the moment, then the changes up to it.
2. The project stops. Its last changes are sent, so this can be undone.
3. The two change places. Only names change on one disk, so it takes as long for 1 GB as for 100.
4. The project starts. If it does not, the old data goes back in place. The same happens when the server restarts anywhere in between.

The disk needs room for a second copy of the database.

## Running it

`docker/vm/recovery.sh` does everything on a Cloud server (`on`, `off`, `status`, `restore <moment>`). The container is set with `RECOVERY_*` variables
(`recovery/settings.py`). It signs in to AWS with the project's identity token, which opens that project's folder only and is renewed by the tools
themselves; `RECOVERY_ENDPOINT`, `RECOVERY_ACCESS_KEY` and `RECOVERY_SECRET_KEY` are for a store of your own.

## Working on it

```sh
cd apps/postgres && uv run pytest                                  # histories, and a swap cut short at every step
docker buildx bake -f docker/bake.hcl postgres --load
apps/postgres/tests/live.sh postgres                               # the real thing against a local store; also: sqlite
```

`docker/check/recovery.py` runs the server scripts on a whole server; CI does it for both databases.
