#!/usr/bin/env bash
# Build the cartridge and open it in VICE.
# Extra arguments go to VICE, for example: ./run.sh -warp
set -e
cd "$(dirname "$0")"

VICE="${VICE:-C:/Games/Commodore 64/GTK3VICE-3.7-win64/bin/x64sc.exe}"

bash build.sh
exec "$VICE" -model newntsc -cartcrt "$(cygpath -m "$PWD/build/ozone4.crt")" "$@"
