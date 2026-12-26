#!/usr/bin/env bash
# Updates ONE service to a version without stopping traffic. Cloud runs it over SSM:  docker/vm/rollout.sh <service> <version>
#
#   1. pull the new image (nothing running is touched if that fails)
#   2. start a second copy of the service next to the running one, and wait until it reports healthy
#   3. stop the old copy gracefully (it finishes the requests it has; the gateway retries any that arrive as it goes)
# If the new copy never becomes healthy it is removed and the old one keeps running: the update fails, the service does not.
# The gateway cannot run twice (it owns the ports) and neither can functions (it owns its small database), so each is replaced in place, a few seconds
# apart; the edge in front of the gateway, and the gateway in front of functions, try again meanwhile.
# Where the services share one container (grouped, in lib.sh) they update as one part, pawabase, the same way. Functions is away until the old container
# has stopped: only one of the two may have its database open.
# Never used for the database, pgbouncer or redis: those are updated by hand.
set -euo pipefail
cd /opt/pawabase
. docker/vm/lib.sh
SERVICE="$1"; VERSION="$2"

if single; then   # one container that owns its files, so there is never a second copy: it stops and the new one starts, a few seconds apart
  [ "$SERVICE" = pawabase ] || { echo "this project runs in one container; only pawabase updates, not $SERVICE" >&2; exit 2; }
  PREVIOUS="$(installed_version pawabase)"
  [ "$PREVIOUS" = "$VERSION" ] && { echo "pawabase is already $VERSION"; exit 0; }
  docker_login
  set_version pawabase "$VERSION"
  if ! docker pull --quiet "$(single_image)"; then
    set_version pawabase "$PREVIOUS"; echo "could not pull pawabase $VERSION; nothing was changed" >&2; exit 1
  fi
  if ! run_single; then
    set_version pawabase "$PREVIOUS"; run_single || true
    echo "pawabase $VERSION did not become healthy; pawabase $PREVIOUS was put back" >&2; exit 1
  fi
  cp versions.env .versions.good; docker image prune -af >/dev/null 2>&1 || true
  echo "pawabase $PREVIOUS -> $VERSION"
  exit 0
fi
PART="$SERVICE"
if grouped; then
  case "$PART" in gateway) ;; pawabase) SERVICE=services ;; *) echo "this project runs its services in one container; update pawabase, not $PART" >&2; exit 2 ;; esac
else case "$SERVICE" in idhub|tablo|storage_api|realtime|control|logs|gateway) ;;
  mail|functions) runs "$SERVICE" || { echo "this project has no $SERVICE" >&2; exit 2; } ;; *) echo "not a service that updates this way: $SERVICE" >&2; exit 2 ;; esac; fi
PREVIOUS="$(installed_version "$PART")"
[ "$PREVIOUS" = "$VERSION" ] && { echo "$PART is already $VERSION"; exit 0; }

docker_login
database_roles   # a new version may count on a role an older deploy.sh did not set
set_version "$PART" "$VERSION"
if ! $COMPOSE pull --quiet "$SERVICE"; then
  set_version "$PART" "$PREVIOUS"; echo "could not pull $PART $VERSION; nothing was changed" >&2; exit 1
fi

back_out() {  # the new copy is not healthy: remove it, keep the old one, put the version back
  set_version "$PART" "$PREVIOUS"
  for id in $($COMPOSE ps -q "$SERVICE"); do case " $OLD " in *" $id "*) ;; *) docker rm -f "$id" >/dev/null 2>&1 || true ;; esac; done
  echo "$PART $VERSION did not become healthy; $PART $PREVIOUS is still running" >&2; exit 1
}

if [ "$SERVICE" = gateway ] || [ "$SERVICE" = functions ]; then
  OLD=""
  if ! $COMPOSE up -d --no-deps --no-build --wait --wait-timeout 120 "$SERVICE"; then
    set_version "$PART" "$PREVIOUS"
    $COMPOSE up -d --no-deps --no-build --wait --wait-timeout 120 "$SERVICE" || true
    echo "$PART $VERSION did not become healthy; $PART $PREVIOUS was put back" >&2; exit 1
  fi
else
  OLD="$($COMPOSE ps -q "$SERVICE" | tr '\n' ' ')"
  $COMPOSE up -d --no-deps --no-build --no-recreate --scale "$SERVICE=2" --wait --wait-timeout 180 "$SERVICE" || back_out
  for id in $OLD; do docker stop -t 30 "$id" >/dev/null && docker rm "$id" >/dev/null; done   # SIGTERM, then up to stop_grace_period for what is in flight
  $COMPOSE up -d --no-deps --no-build --no-recreate --scale "$SERVICE=1" "$SERVICE"
fi
cp versions.env .versions.good
echo "$PART $PREVIOUS -> $VERSION"
