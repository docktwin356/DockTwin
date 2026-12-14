#!/bin/bash
# Re-renders all marketing images and videos into marketing/out (and hero/social preview into assets/).
# Videos: bin/mix --plan measures the voice-overs in audio/, bin/video renders silent videos stretched to fit
# them into out/silent, then bin/mix adds voice, music and sound effects into out/.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p out/silent bin
swiftc -O Scene.swift Compose.swift images/main.swift -o bin/images
swiftc -O Scene.swift Compose.swift video/main.swift -o bin/video
swiftc -O mix/main.swift -o bin/mix
./bin/images out ../assets
./bin/mix --plan
./bin/video out/silent
./bin/mix
