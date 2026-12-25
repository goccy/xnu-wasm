#!/bin/sh
# Prepares a checkout of XNU for patches/xnu: takes out two parts whose
# licenses do not go with the rest, and puts in what replaces the first.
#
#   - Apple's corecrypto, whose notice does not allow redistribution. An
#     MPL-2.0 implementation of the same interface takes its place: its
#     headers in EXTERNAL_HEADERS/corecrypto, and in osfmk/corecrypto the
#     sources the kernel is linked with, which osfmk/conf/files names.
#   - The header of the emulator kwemu, GPL-2.0-or-later. The kernel takes
#     the processor its programs run on from the host instead
#     (osfmk/wasm/guest_cpu.h).
#
# usage: prepare-xnu.sh XNU CORECRYPTO
#   XNU         a git checkout of XNU; the change is staged in it
#   CORECRYPTO  a checkout of the implementation to use
#
# This is a script because a patch would hold the text of the files it
# removes.
set -eu
xnu=$1
cc=$2
own=$(cd "$(dirname "$0")/../corecrypto" && pwd)

headers=EXTERNAL_HEADERS/corecrypto
sources=osfmk/corecrypto

git -C "$xnu" rm -r -q "$headers" "$sources" osfmk/arm64/corecrypto
# xnu-unkernel's own file (APSL-2.0): what the corecrypto kext does on a Mac.
git -C "$xnu" checkout -q HEAD -- "$sources/ccwasm_provider.c"

mkdir -p "$xnu/$headers" "$xnu/$sources"
cp "$cc"/*/include/corecrypto/*.h "$xnu/$headers/"
cp "$cc/ccder/include/ccder_blob.h" "$xnu/EXTERNAL_HEADERS/"
for f in cc_abort cc_clear cc_cmp_safe cc_copy cc_try_abort; do
	cp "$cc/cc/src/$f.c" "$xnu/$sources/"
done
for f in ccdigest ccdigest_init ccdigest_update ccdigest_final ccdigest_final_64be ccdigest_final_64le; do
	cp "$cc/ccdigest/src/$f.c" "$xnu/$sources/"
done
cp "$cc"/ccsha2/src/*.[ch] "$cc"/cchmac/src/*.c "$cc"/ccmode/src/cbc/cccbc_*.c "$xnu/$sources/"
cp "$cc/ccsha1/src/ccsha1_ltc.c" "$cc/ccsha1/src/ccsha1_initial_state.c" \
	"$cc/ccmd5/src/ccmd5_ltc.c" "$cc/ccdrbg/src/ccdrbg.c" "$cc/LICENSE" "$xnu/$sources/"
cp "$own"/*.c "$xnu/$sources/"
git -C "$xnu" add "$headers" EXTERNAL_HEADERS/ccder_blob.h "$sources"
git -C "$xnu" rm -q osfmk/wasm/kw_emu.h
