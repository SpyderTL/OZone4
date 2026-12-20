#!/usr/bin/env bash
# Build only the PRG image and open it in VICE with autostart.
# Extra arguments go to VICE, for example: ./run-prg.sh -warp
set -e
cd "$(dirname "$0")"

VICE="${VICE:-C:/Games/Commodore 64/GTK3VICE-3.7-win64/bin/x64sc.exe}"

bash build.sh prg
exec "$VICE" -model newntsc -autostartprgmode 1 -autostart "$(cygpath -m "$PWD/build/ozone4.prg")" "$@"
