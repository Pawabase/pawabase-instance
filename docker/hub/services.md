# Pawabase services

The eight services of a [Pawabase](https://github.com/Pawabase/pawabase) project in one container: sign-in, data API, files, realtime, mail, functions, control and logs. They share their processes, one for each CPU, which takes much less memory than eight containers.

It is for servers with one or two CPUs, beside the project's own Postgres, PgBouncer, Redis and gateway. It is not meant to be run alone: for everything in a single container, use [`pawabase/pawabase`](https://hub.docker.com/r/pawabase/pawabase).

```sh
docker compose -f compose.yml -f docker/compose/grouped.yml up -d
```

- `PAWABASE_VERSION` picks the version. It is the same as the version of `pawabase/pawabase`, and both are released together.
- `PAWABASE_SHARED` is how many processes there are.

Source and releases: https://github.com/Pawabase/pawabase/releases?q=pawabase-v
