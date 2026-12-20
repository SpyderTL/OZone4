#!/usr/bin/env bash
# Build only the PRG image, put it on a D64 disk, mount the disk in VICE,
# and autostart the OS from drive 8.
# Extra arguments go to VICE, for example: ./run-prg.sh -warp
set -e
cd "$(dirname "$0")"

VICE="${VICE:-C:/Games/Commodore 64/GTK3VICE-3.7-win64/bin/x64sc.exe}"
C1541="${C1541:-$(dirname "$VICE")/c1541.exe}"
D64="$PWD/build/ozone4.d64"

bash build.sh prg

rm -f "$D64"
"$C1541" -format "ozone4,oz" d64 "$(cygpath -m "$D64")" \
    -write "$(cygpath -m "$PWD/build/ozone4.prg")" ozone4.prg

D64_VICE="$(cygpath -m "$D64")"
exec "$VICE" -model newntsc -fs8 "$D64_VICE" -autostart "$D64_VICE" "$@"
