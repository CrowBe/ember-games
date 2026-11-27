#!/usr/bin/env bash
# Render the Doctor game's art to PNG sheets on the host (needs cairo). The drawing code is the same
# portable C the iPad build uses (Sources/Play/EGDoctorDraw*.h).
# Usage: tools/preview_doctor.sh [out dir]   (default /tmp/doctor-preview)
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:-/tmp/doctor-preview}
mkdir -p "$out"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
clang -std=gnu11 -O1 -Wall -Wno-unused-function $(pkg-config --cflags cairo) -ISources/Play \
	-o "$tmp/preview" tools/test/doctor_preview.c $(pkg-config --libs cairo) -lm
"$tmp/preview" "$out"
