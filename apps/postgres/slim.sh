#!/usr/bin/env bash
# slim.sh <base> <out>: a system in <out> with Postgres, Python, the recovery tools and every library they load, on what <base> (a bare Debian) has.
set -euo pipefail
BASE="$1"; OUT="$2"; PG=/usr/lib/postgresql/16; PY=$(readlink -f /usr/lib/python3.*)
take() { [ -e "$OUT$1" ] || cp -a --parents "$1" "$OUT"; }
cp -a "$BASE" "$OUT"
# nothing is ever installed in a running database: no package manager, no Perl, no tables of old character sets (Postgres has its own)
(cd "$OUT" && rm -rf usr/bin/{perl*,sqv,apt*,dpkg*,deb*,localedef} usr/sbin/{dpkg*,debconf*} usr/lib/{apt,dpkg} usr/lib/*/{perl-base,gconv,libapt-*,libdb-*} \
  usr/share/{doc,man,info,locale,perl5,debconf,bash-completion,common-licenses,lintian,keyrings} var/lib/{apt,dpkg}/* var/cache/* var/log/*)
cp /var/lib/dpkg/status "$OUT/var/lib/dpkg/status"   # which packages this is made of, for security scanners
cp -a /etc/passwd /etc/group /etc/shadow /etc/gshadow "$OUT/etc/"   # the postgres user, with the number every existing volume belongs to

# never used here: the compiler for long queries (jit is off in compose.yml), headers for building extensions, and tools for other work
rm -rf $PG/lib/bitcode $PG/lib/llvmjit* $PG/lib/pgxs /usr/share/postgresql/16/man $PG/bin/{pgbench,pg_test_fsync,pg_test_timing,pg_upgrade,oid2name,vacuumlo,pg_config}
# Python's own tests, editors and installers
rm -rf $PY/{test,idlelib,ensurepip,pydoc_data,tkinter,turtledemo,lib2to3,distutils,venv,unittest,turtle.py,_pyrepl,curses} $PY/config-* $PY/lib-dynload/*test*; find $PY -name __pycache__ -prune -exec rm -rf {} +
# started often (every question of docker/vm/recovery.sh), so compiled once here
python3 -m compileall -q $PY >/dev/null || true

for path in $PG /usr/share/postgresql "$PY" /usr/bin/python3 "$(readlink -f /usr/bin/python3)" /usr/local/bin/{gosu,docker-entrypoint.sh,docker-ensure-initdb.sh,docker-enforce-initdb.sh,wal-g,litestream} \
  /usr/lib/locale /usr/share/zoneinfo /etc/ssl/certs/ca-certificates.crt /etc/postgresql-common; do
  [ ! -e "$path" ] || cp -a --parents "$path" "$OUT"
done
find "$OUT" -type f \( -perm -u+x -o -name '*.so*' \) -print0 | { xargs -0 -n1 ldd 2>/dev/null || true; } | awk '$2 == "=>" && $3 ~ /^\// {print $3}' | sed 's|^/lib|/usr/lib|' | sort -u | while read -r lib; do
  take "$lib"; take "$(readlink -f "$lib")"
done

missing="$(find "$OUT/usr" -type f \( -perm -u+x -o -name '*.so*' \) | sed "s|^$OUT||" | chroot "$OUT" xargs -n1 ldd 2>/dev/null | grep 'not found' | sort -u || true)"
[ -z "$missing" ] || { echo "libraries that were left behind: $missing" >&2; exit 1; }
