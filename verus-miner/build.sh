#!/usr/bin/env bash
# Builds the miner with clang 18 or newer: ./build.sh OUTPUT [extra clang flags...]
# CC and CXX choose the compiler (default clang / clang++). Needs libcurl, jansson and OpenSSL (libcrypto).
set -euo pipefail
cd "$(dirname "$0")"
out=$1; shift
CC=${CC:-clang}; CXX=${CXX:-clang++}

# Without jump tables for small switches the hash's 8-way case switch is 4-10% slower on clang 18+.
jt=-aarch64-min-jump-table-entries=4
flags=(-O3 -flto -ffinite-loops -ffast-math -funroll-loops -finline-functions -fomit-frame-pointer
	-fno-stack-protector -falign-functions=16 -mfix-cortex-a53-835769 -march=armv8-a+crypto -mtune=cortex-a53
	-flax-vector-conversions -fno-strict-aliasing -pthread -w -mllvm "$jt" -I. -DHAVE_CONFIG_H
	-DVERUS_X2 -DVERUS_AUTO -DVERUS_PERCORE -DVERUS_PRISTINE "$@")

obj=$(mktemp -d); trap 'rm -rf "$obj"' EXIT
pids=()
for f in crc32.c verus/haraka.c verus/haraka_portable.c; do
	"$CC" "${flags[@]}" -c "$f" -o "$obj/$(basename "$f").o" & pids+=($!)
done
for f in ccminer fee pools util bench api hashlog stats sysinfos bignum equi/equi-stratum verus/verusscan verus/verus_clhash_portable; do
	"$CXX" -std=gnu++14 "${flags[@]}" -c "$f.cpp" -o "$obj/$(basename "$f").o" & pids+=($!)
done
for p in "${pids[@]}"; do wait "$p"; done
"$CXX" "${flags[@]}" -fuse-ld=lld -Wl,-mllvm,"$jt" "$obj"/*.o -lcurl -ljansson -lcrypto ${LIBS:-} -o "$out"
