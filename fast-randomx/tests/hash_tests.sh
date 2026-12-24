#!/usr/bin/env bash
# XMRig writes nothing to a plain file on stdout, so the runs log with --log-file.
# Checks that the miners give the official RandomX results: XMRig's --bench hashes a fixed set of inputs and
# prints one sum, which must equal the reference sum from XMRig's own table (BenchState_test.h, 2+ threads).
# Usage: hash_tests.sh FOLDER_WITH_xmrig-stock_AND_xmrig-fast
# 250K is the smallest size a release build accepts; one run takes about 2 minutes on a 4-core ARM machine.
set -uo pipefail
dir=$1; size=250K
declare -A want=(
	[rx/0:250K]=7D6054757BB08A63 [rx/2:250K]=18CF741A71484072 [rx/zecnero2:250K]=85507AECB4CCA1A6
)
threads=$(( $(nproc) < 2 ? 2 : $(nproc) ))
log=$(mktemp); failed=0

# prints the hash sum and speed of one benchmark run
bench() {
	rm -f "$log"; "$@" --bench="$size" -t "$threads" --no-color --log-file="$log" > "$log.out" 2>&1 & pid=$!
	for _ in $(seq 1800); do grep -q 'hash sum' "$log" && break; kill -0 $pid 2>/dev/null || break; sleep 1; done
	kill $pid 2>/dev/null; wait $pid 2>/dev/null
	grep -o 'benchmark finished.*' "$log" | sed 's/.*(\(.*h\/s\)).*= *\([0-9A-F]*\).*/\2 \1/'
}

check() {
	local label=$1; shift
	read -r got speed < <(bench "$@")
	if [ "${got:-}" = "${want[$algo:$size]}" ]; then echo "PASS $algo $label ($speed)"
	else echo "FAIL $algo $label: got '${got:-nothing}', want ${want[$algo:$size]}"; tail -20 "$log" "$log.out"; failed=1; fi
}

# every prefetch setting on Monero (the default is 1); the defaults on RandomX v2 and Zecnero
for algo in rx/0 rx/2 rx/zecnero2; do
	check stock "$dir/xmrig-stock" -a "$algo"
	check "fast default" "$dir/xmrig-fast" -a "$algo"
done
algo=rx/2; check "fast CH_RX_PREFETCH=6" env CH_RX_PREFETCH=6 "$dir/xmrig-fast" -a "$algo"
algo=rx/0; for p in 0 2 3 4 5 6; do check "fast CH_RX_PREFETCH=$p" env CH_RX_PREFETCH=$p "$dir/xmrig-fast" -a "$algo"; done
rm -f "$log" "$log.out"
exit $failed
