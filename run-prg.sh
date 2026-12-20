#!/usr/bin/env bash
# Build the PRG image, put it on a disk image, and open VICE at BASIC.
# In BASIC: LOAD"OZONE4.PRG",8,1  then  SYS 16384
# Extra arguments go to VICE, for example: ./run-prg.sh -warp
set -e
cd "$(dirname "$0")"

VICE="${VICE:-C:/Games/Commodore 64/GTK3VICE-3.7-win64/bin/x64sc.exe}"
C1541="${C1541:-$(dirname "$VICE")/c1541.exe}"

bash build.sh
rm -f build/ozone4.d64
"$C1541" -format "ozone,01" d64 build/ozone4.d64 -write build/ozone4.prg ozone4.prg >/dev/null
exec "$VICE" -model newntsc -8 "$(cygpath -m "$PWD/build/ozone4.d64")" "$@"
