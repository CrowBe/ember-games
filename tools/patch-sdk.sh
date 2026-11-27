#!/usr/bin/env bash
# Make the theos/sdks iPhoneOS10.3 SDK link armv7 with the Linux ld64-609 toolchain.
#  1. The v1 .tbd stubs list i386/x86_64 next to arm archs, which ld64-609 reads
#     as "built for iOS Simulator"; drop the simulator archs.
#  2. libsystem_platform.tbd omits the resolver-backed string routines
#     (memset, memcpy, ...); add them back. The binary binds them through
#     libSystem's re-exports, so dyld finds them in libsystem_platform at runtime.
# Idempotent: safe to run repeatedly.
set -euo pipefail
THEOS="${THEOS:-$HOME/theos}"
SDK="$THEOS/sdks/iPhoneOS10.3.sdk"
[[ -d "$SDK" ]] || "$THEOS/bin/install-sdk" iPhoneOS10.3
stamp="$SDK/.ember-patched"
[[ -f "$stamp" ]] && { echo "SDK already patched: $SDK"; exit 0; }

find "$SDK" -name '*.tbd' -exec sed -i -E 's/, i386, x86_64//g; s/\[ i386, x86_64 \]/[ ]/g' {} +

plat="$SDK/usr/lib/system/libsystem_platform.tbd"
syms="_bcmp, _bzero, _memccpy, _memchr, _memcmp, _memcpy, _memmove, _memset, _memset_pattern16, _memset_pattern4, _memset_pattern8, _strchr, _strcmp, _strncmp, "
# Insert into the first exports symbol list.
sed -i "0,/symbols: *\[ /s//&$syms/" "$plat"
grep -q "_memset, " "$plat"
touch "$stamp"
echo "Patched $SDK"
