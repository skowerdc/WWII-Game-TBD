#!/bin/bash
# Builds both versions and publishes a GitHub release. Every installed game picks it up at its next start.
# Usage: tools/release.sh "What is new". The version comes from project.godot and must be higher than the last release.
set -e; cd "$(dirname "$0")/.."; V=$(grep -oP 'config/version="\K[^"]+' project.godot); R=skowerdc/WWII-Game-TBD; mkdir -p build/linux build/rel
godot --headless --import >/dev/null 2>&1; godot --headless --export-release Windows build/BootsAndBrass.exe; godot --headless --export-release Linux build/linux/BootsAndBrass.x86_64
python3 - "$V" <<'P'
import zipfile,sys
for n,f,a in(('Windows','build/BootsAndBrass.exe','BootsAndBrass.exe'),('Linux','build/linux/BootsAndBrass.x86_64','BootsAndBrass.x86_64')):
    z=zipfile.ZipFile(f'build/rel/BootsAndBrass-{sys.argv[1]}-{n}.zip','w',zipfile.ZIP_DEFLATED);z.write(f,a);z.write('README.md','README.md');z.write('assets/sfx/CREDITS.md','SOUND_CREDITS.md');z.close()
P
[ -n "$NO_PUBLISH" ] || gh release create "v$V" build/rel/BootsAndBrass-"$V"-*.zip -R $R --target main -t "Boots and Brass $V" -n "$1"
echo "RELEASED $V"
