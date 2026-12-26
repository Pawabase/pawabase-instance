#!/bin/sh
# recovery watch | status | ... : what keeps this database's history (docker/vm/recovery.sh)
cd /srv && exec python3 -m recovery "$@"
