#!/usr/bin/env bash
# Checks every hash version the miner can pick against reference results. Runs on ARM64, or elsewhere with
# RUNNER=qemu-aarch64-static and a cross compiler in FLAGS (for example FLAGS="--target=aarch64-linux-gnu -static").
set -euo pipefail
cd "$(dirname "$0")/.."
CC=${CC:-clang}; CXX=${CXX:-clang++}
o=$(mktemp -d); trap 'rm -rf "$o"' EXIT
prod="-DVERUS_X2 -DVERUS_AUTO -DVERUS_PERCORE -DVERUS_PRISTINE"
f="-O3 -ffast-math -march=armv8-a+crypto -flax-vector-conversions -fno-strict-aliasing -fuse-ld=lld -I. -Iverus -w ${FLAGS:-}"
$CC $f -c verus/haraka.c -o "$o/haraka.o"
$CC $f -c verus/haraka_portable.c -o "$o/portable.o"
$CXX $f -std=gnu++14 $prod -c verus/verus_clhash_portable.cpp -o "$o/clhash.o"

run() { # name, count, source, flags...
	local name=$1 count=$2 src=$3; shift 3
	$CXX $f -std=gnu++14 "$@" "tests/$src.cpp" "$o"/{haraka,portable,clhash}.o -o "$o/$name"
	${RUNNER:-} "$o/$name" $count > "$o/$name.log" 2>&1 || true
	echo "$name: $(grep -E 'PASS|FAIL' "$o/$name.log" || tail -3 "$o/$name.log")"
	grep -q PASS "$o/$name.log" && ! grep -q FAIL "$o/$name.log"
}
v23=-DVERUS_TEST_V23
jobs=(
	"known-hashes '' verus_kattest"
	"reference 20000 verus_reftest"
	"share-check-2.2 20000 verus_fullchecktest"
	"share-check-2.3 20000 verus_fullchecktest $v23"
	"target-edge-2.2 5000 verus_fullcheckboundary $prod"
	"target-edge-2.3 5000 verus_fullcheckboundary $prod $v23"
	"scan-2.2 100 verus_keypicktest $prod"
	"scan-2.3 100 verus_keypicktest $prod $v23"
)
# lanes:version, as chosen per core in verus/verusscan.cpp
for t in 2:7552 2:483 2:419 2:384 2:2467 3:419 3:2467 1:263296 1:396416; do
	jobs+=("${t%:*}x${t#*:}-2.2 20000 verus_x2test $prod -DVERUS_LANES=${t%:*} -DVERUS_SEL_FORCE=${t#*:}")
	jobs+=("${t%:*}x${t#*:}-2.3 20000 verus_x2test $prod $v23 -DVERUS_LANES=${t%:*} -DVERUS_SEL_FORCE=${t#*:}")
done
for t in 4:2467 2:1644174720; do   # 2.3 only
	jobs+=("${t%:*}x${t#*:}-2.3 20000 verus_x2test $prod $v23 -DVERUS_LANES=${t%:*} -DVERUS_SEL_FORCE=${t#*:}")
done

failed=0; pids=()
for j in "${jobs[@]}"; do
	while [ "$(jobs -rp | wc -l)" -ge "$(nproc)" ]; do sleep 0.1; done
	eval "run $j" & pids+=($!)
done
for p in "${pids[@]}"; do wait "$p" || failed=1; done
[ $failed = 0 ] && echo "All ${#jobs[@]} hash tests passed" || { echo "Hash tests FAILED"; exit 1; }
